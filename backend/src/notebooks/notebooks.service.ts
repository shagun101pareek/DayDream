import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { CreateNotebookDto, UpdateNotebookDto } from './dto/notebook.dto';

@Injectable()
export class NotebooksService {
  constructor(private readonly prisma: PrismaService) {}

  async listForUser(userId: string) {
    return this.prisma.notebook.findMany({
      where: {
        workspace: {
          members: { some: { userId } },
        },
      },
      orderBy: { updatedAt: 'desc' },
      include: {
        _count: { select: { pages: true } },
      },
    });
  }

  async create(userId: string, dto: CreateNotebookDto) {
    const membership = await this.prisma.workspaceMember.findFirst({
      where: { userId },
      orderBy: { createdAt: 'asc' },
    });
    if (!membership) {
      throw new ForbiddenException('No workspace available for this user.');
    }

    return this.prisma.notebook.create({
      data: {
        workspaceId: membership.workspaceId,
        ownerId: userId,
        title: dto.title.trim(),
        coverStyle: dto.coverStyle?.trim() || 'lilac',
        pages: {
          create: {
            pageIndex: 0,
            width: 834,
            height: 1112,
            backgroundStyle: 'blank',
          },
        },
      },
      include: {
        _count: { select: { pages: true } },
      },
    });
  }

  async get(userId: string, notebookId: string) {
    const notebook = await this.requireAccessibleNotebook(userId, notebookId);
    return this.prisma.notebook.findUniqueOrThrow({
      where: { id: notebook.id },
      include: {
        pages: { orderBy: { pageIndex: 'asc' } },
        _count: { select: { pages: true } },
      },
    });
  }

  async update(userId: string, notebookId: string, dto: UpdateNotebookDto) {
    await this.requireAccessibleNotebook(userId, notebookId, true);
    return this.prisma.notebook.update({
      where: { id: notebookId },
      data: {
        title: dto.title?.trim(),
        coverStyle: dto.coverStyle?.trim(),
      },
      include: {
        _count: { select: { pages: true } },
      },
    });
  }

  async remove(userId: string, notebookId: string) {
    await this.requireAccessibleNotebook(userId, notebookId, true);
    await this.prisma.notebook.delete({ where: { id: notebookId } });
    return { deleted: true };
  }

  async requireAccessibleNotebook(
    userId: string,
    notebookId: string,
    requireEdit = false,
  ) {
    const notebook = await this.prisma.notebook.findUnique({
      where: { id: notebookId },
      include: {
        workspace: {
          include: {
            members: { where: { userId } },
          },
        },
      },
    });

    if (!notebook || notebook.workspace.members.length === 0) {
      throw new NotFoundException('Notebook not found.');
    }

    const role = notebook.workspace.members[0]?.role;
    if (requireEdit && role === 'VIEWER') {
      throw new ForbiddenException('Viewer cannot modify this notebook.');
    }

    return notebook;
  }
}
