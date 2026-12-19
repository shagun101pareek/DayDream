import {
  BadRequestException,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { NotebooksService } from '../notebooks/notebooks.service';
import type { ClientDocumentOp, ServerDocumentOp } from './collab.types';

const PERSISTED_KINDS = new Set([
  'page.add',
  'page.delete',
  'page.reorder',
  'drawing.replace',
  'doc.meta',
]);

@Injectable()
export class CollabService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notebooks: NotebooksService,
  ) {}

  async authorizeJoin(userId: string, notebookId: string) {
    await this.ensureNotebook(userId, notebookId);
    const notebook = await this.notebooks.requireAccessibleNotebook(
      userId,
      notebookId,
    );
    const role = notebook.workspace.members[0]?.role ?? 'VIEWER';
    const user = await this.prisma.user.findUniqueOrThrow({
      where: { id: userId },
      select: { id: true, displayName: true },
    });
    return { notebook, role, user };
  }

  private async ensureNotebook(userId: string, notebookId: string) {
    const existing = await this.prisma.notebook.findUnique({
      where: { id: notebookId },
      include: {
        workspace: { include: { members: { where: { userId } } } },
      },
    });
    if (existing) {
      if (existing.workspace.members.length === 0) {
        throw new ForbiddenException('Notebook not accessible.');
      }
      return;
    }

    const membership = await this.prisma.workspaceMember.findFirst({
      where: { userId },
      orderBy: { createdAt: 'asc' },
    });
    if (!membership) {
      throw new BadRequestException('No workspace available for this user.');
    }

    await this.prisma.notebook.create({
      data: {
        id: notebookId,
        workspaceId: membership.workspaceId,
        ownerId: userId,
        title: 'Untitled Notebook',
        coverStyle: 'lilac',
        pages: {
          create: {
            pageIndex: 0,
            width: 834,
            height: 1112,
            backgroundStyle: 'blank',
          },
        },
      },
    });
  }

  async authorizeEdit(userId: string, notebookId: string) {
    const notebook = await this.notebooks.requireAccessibleNotebook(
      userId,
      notebookId,
      true,
    );
    const role = notebook.workspace.members[0]?.role ?? 'VIEWER';
    if (role === 'VIEWER') {
      throw new ForbiddenException('Viewer cannot submit document ops.');
    }
    return notebook;
  }

  async latestSequence(notebookId: string): Promise<number> {
    const result = await this.prisma.documentOperation.aggregate({
      where: { notebookId },
      _max: { sequence: true },
    });
    return result._max.sequence ?? 0;
  }

  async listOps(userId: string, notebookId: string, afterSequence = 0) {
    await this.notebooks.requireAccessibleNotebook(userId, notebookId);
    const rows = await this.prisma.documentOperation.findMany({
      where: {
        notebookId,
        sequence: { gt: afterSequence },
      },
      orderBy: { sequence: 'asc' },
      take: 500,
    });

    const actorIds = [...new Set(rows.map((row) => row.actorId))];
    const actors = await this.prisma.user.findMany({
      where: { id: { in: actorIds } },
      select: { id: true, displayName: true },
    });
    const names = new Map(actors.map((a) => [a.id, a.displayName]));

    return {
      notebookId,
      latestSequence: await this.latestSequence(notebookId),
      ops: rows.map((row) => this.toServerOp(row, names.get(row.actorId))),
    };
  }

  async roomStatus(userId: string, notebookId: string) {
    await this.notebooks.requireAccessibleNotebook(userId, notebookId);
    return {
      notebookId,
      latestSequence: await this.latestSequence(notebookId),
      opCount: await this.prisma.documentOperation.count({
        where: { notebookId },
      }),
    };
  }

  async acceptOp(
    userId: string,
    displayName: string,
    notebookId: string,
    clientOp: ClientDocumentOp,
  ): Promise<{ op: ServerDocumentOp; duplicate: boolean }> {
    if (!clientOp?.opId || !clientOp.kind) {
      throw new BadRequestException('opId and kind are required.');
    }
    if (clientOp.documentId && clientOp.documentId !== notebookId) {
      throw new BadRequestException('documentId must match the room notebook.');
    }

    await this.authorizeEdit(userId, notebookId);

    if (!PERSISTED_KINDS.has(clientOp.kind)) {
      // Ephemeral (e.g. presence.ping) — acknowledge without persistence.
      const sequence = await this.latestSequence(notebookId);
      return {
        duplicate: false,
        op: {
          opId: clientOp.opId,
          documentId: notebookId,
          actorId: userId,
          actorDisplayName: displayName,
          kind: clientOp.kind,
          pageId: clientOp.pageId ?? null,
          payload: clientOp.payload ?? {},
          sequence,
          createdAt: new Date().toISOString(),
        },
      };
    }

    const existing = await this.prisma.documentOperation.findUnique({
      where: {
        notebookId_opId: { notebookId, opId: clientOp.opId },
      },
    });
    if (existing) {
      return {
        duplicate: true,
        op: this.toServerOp(existing, displayName),
      };
    }

    const nextSequence = (await this.latestSequence(notebookId)) + 1;
    try {
      const created = await this.prisma.documentOperation.create({
        data: {
          notebookId,
          opId: clientOp.opId,
          actorId: userId,
          sequence: nextSequence,
          kind: clientOp.kind,
          pageId: clientOp.pageId ?? null,
          payload: (clientOp.payload ?? {}) as Prisma.InputJsonValue,
        },
      });

      await this.prisma.notebook.update({
        where: { id: notebookId },
        data: { updatedAt: new Date() },
      });

      return {
        duplicate: false,
        op: this.toServerOp(created, displayName),
      };
    } catch (error) {
      if (
        error instanceof Prisma.PrismaClientKnownRequestError &&
        error.code === 'P2002'
      ) {
        const again = await this.prisma.documentOperation.findUnique({
          where: {
            notebookId_opId: { notebookId, opId: clientOp.opId },
          },
        });
        if (again) {
          return { duplicate: true, op: this.toServerOp(again, displayName) };
        }
      }
      throw error;
    }
  }

  private toServerOp(
    row: {
      opId: string;
      notebookId: string;
      actorId: string;
      kind: string;
      pageId: string | null;
      payload: Prisma.JsonValue;
      sequence: number;
      createdAt: Date;
    },
    displayName?: string,
  ): ServerDocumentOp {
    return {
      opId: row.opId,
      documentId: row.notebookId,
      actorId: row.actorId,
      actorDisplayName: displayName,
      kind: row.kind,
      pageId: row.pageId,
      payload:
        row.payload && typeof row.payload === 'object' && !Array.isArray(row.payload)
          ? (row.payload as Record<string, unknown>)
          : {},
      sequence: row.sequence,
      createdAt: row.createdAt.toISOString(),
    };
  }
}
