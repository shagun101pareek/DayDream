import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { NotebooksService } from '../notebooks/notebooks.service';
import { ObjectStorageService } from '../storage/object-storage.service';

@Injectable()
export class SyncService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notebooks: NotebooksService,
    private readonly storage: ObjectStorageService,
  ) {}

  async getStatus(userId: string, notebookId: string) {
    await this.notebooks.requireAccessibleNotebook(userId, notebookId);
    const snapshot = await this.prisma.documentSnapshot.findUnique({
      where: { notebookId },
    });

    return {
      notebookId,
      hasSnapshot: snapshot != null,
      contentRevision: snapshot?.contentRevision ?? 0,
      byteSize: snapshot?.byteSize ?? 0,
      checksumSha256: snapshot?.checksumSha256 ?? null,
      contentType: snapshot?.contentType ?? null,
      objectKey: snapshot?.objectKey ?? null,
      updatedAt: snapshot?.updatedAt ?? null,
    };
  }

  async uploadDocument(
    userId: string,
    notebookId: string,
    body: Buffer,
    options: {
      contentType?: string;
      contentRevision?: number;
      title?: string;
      coverStyle?: string;
    },
  ) {
    if (!body || body.byteLength === 0) {
      throw new BadRequestException('Document body is empty.');
    }
    if (body.byteLength > 25 * 1024 * 1024) {
      throw new BadRequestException('Document exceeds 25MB limit.');
    }

    await this.ensureNotebook(userId, notebookId, options.title, options.coverStyle);

    const contentType = options.contentType ?? 'application/json';
    const objectKey = `notebooks/${notebookId}/document.json`;
    const stored = await this.storage.putObjectWithMeta(objectKey, body, contentType);

    const nextRevision =
      options.contentRevision ??
      ((
        await this.prisma.documentSnapshot.findUnique({
          where: { notebookId },
          select: { contentRevision: true },
        })
      )?.contentRevision ?? 0) + 1;

    const snapshot = await this.prisma.documentSnapshot.upsert({
      where: { notebookId },
      create: {
        notebookId,
        objectKey: stored.key,
        contentRevision: nextRevision,
        byteSize: stored.byteSize,
        checksumSha256: stored.checksumSha256,
        contentType: stored.contentType,
      },
      update: {
        objectKey: stored.key,
        contentRevision: nextRevision,
        byteSize: stored.byteSize,
        checksumSha256: stored.checksumSha256,
        contentType: stored.contentType,
      },
    });

    await this.prisma.notebook.update({
      where: { id: notebookId },
      data: {
        updatedAt: new Date(),
        ...(options.title ? { title: options.title.trim() } : {}),
      },
    });

    return {
      notebookId,
      contentRevision: snapshot.contentRevision,
      byteSize: snapshot.byteSize,
      checksumSha256: snapshot.checksumSha256,
      contentType: snapshot.contentType,
      objectKey: snapshot.objectKey,
      updatedAt: snapshot.updatedAt,
    };
  }

  async downloadDocument(userId: string, notebookId: string) {
    await this.notebooks.requireAccessibleNotebook(userId, notebookId);
    const snapshot = await this.prisma.documentSnapshot.findUnique({
      where: { notebookId },
    });
    if (!snapshot) {
      throw new NotFoundException('No cloud snapshot for this notebook.');
    }

    const object = await this.storage.getObject(snapshot.objectKey);
    if (!object) {
      throw new NotFoundException('Snapshot object missing from storage.');
    }

    return {
      body: object.body,
      contentType: snapshot.contentType || object.contentType,
      contentRevision: snapshot.contentRevision,
      checksumSha256: snapshot.checksumSha256,
      updatedAt: snapshot.updatedAt,
    };
  }

  private async ensureNotebook(
    userId: string,
    notebookId: string,
    title?: string,
    coverStyle?: string,
  ) {
    const existing = await this.prisma.notebook.findUnique({
      where: { id: notebookId },
      include: {
        workspace: {
          include: { members: { where: { userId } } },
        },
      },
    });

    if (existing) {
      if (existing.workspace.members.length === 0) {
        throw new NotFoundException('Notebook not found.');
      }
      return existing;
    }

    const membership = await this.prisma.workspaceMember.findFirst({
      where: { userId },
      orderBy: { createdAt: 'asc' },
    });
    if (!membership) {
      throw new BadRequestException('No workspace available for this user.');
    }

    return this.prisma.notebook.create({
      data: {
        id: notebookId,
        workspaceId: membership.workspaceId,
        ownerId: userId,
        title: (title?.trim() || 'Untitled Notebook').slice(0, 120),
        coverStyle: coverStyle?.trim() || 'lilac',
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
}
