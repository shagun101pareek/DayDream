import {
  BadRequestException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service';
import { NotebooksService } from '../notebooks/notebooks.service';
import { CreatePageDto, UpdatePageDto } from './dto/page.dto';

@Injectable()
export class PagesService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notebooks: NotebooksService,
  ) {}

  async list(userId: string, notebookId: string) {
    await this.notebooks.requireAccessibleNotebook(userId, notebookId);
    return this.prisma.page.findMany({
      where: { notebookId },
      orderBy: { pageIndex: 'asc' },
    });
  }

  async create(userId: string, notebookId: string, dto: CreatePageDto) {
    await this.notebooks.requireAccessibleNotebook(userId, notebookId, true);

    const nextIndex =
      dto.pageIndex ??
      ((
        await this.prisma.page.aggregate({
          where: { notebookId },
          _max: { pageIndex: true },
        })
      )._max.pageIndex ?? -1) + 1;

    const page = await this.prisma.page.create({
      data: {
        notebookId,
        pageIndex: nextIndex,
        width: dto.width ?? 834,
        height: dto.height ?? 1112,
        backgroundStyle: dto.backgroundStyle ?? 'blank',
      },
    });

    await this.prisma.notebook.update({
      where: { id: notebookId },
      data: { updatedAt: new Date() },
    });

    return page;
  }

  async update(userId: string, pageId: string, dto: UpdatePageDto) {
    const page = await this.prisma.page.findUnique({ where: { id: pageId } });
    if (!page) {
      throw new NotFoundException('Page not found.');
    }
    await this.notebooks.requireAccessibleNotebook(userId, page.notebookId, true);

    const updated = await this.prisma.page.update({
      where: { id: pageId },
      data: {
        pageIndex: dto.pageIndex,
        width: dto.width,
        height: dto.height,
        backgroundStyle: dto.backgroundStyle,
        contentRevision: dto.contentRevision,
      },
    });

    await this.prisma.notebook.update({
      where: { id: page.notebookId },
      data: { updatedAt: new Date() },
    });

    return updated;
  }

  async remove(userId: string, pageId: string) {
    const page = await this.prisma.page.findUnique({ where: { id: pageId } });
    if (!page) {
      throw new NotFoundException('Page not found.');
    }
    await this.notebooks.requireAccessibleNotebook(userId, page.notebookId, true);

    const count = await this.prisma.page.count({
      where: { notebookId: page.notebookId },
    });
    if (count <= 1) {
      throw new BadRequestException('A notebook needs at least one page.');
    }

    await this.prisma.page.delete({ where: { id: pageId } });
    await this.prisma.notebook.update({
      where: { id: page.notebookId },
      data: { updatedAt: new Date() },
    });

    return { deleted: true };
  }
}
