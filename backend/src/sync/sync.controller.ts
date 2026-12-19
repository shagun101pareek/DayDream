import {
  Controller,
  Get,
  Headers,
  Param,
  ParseUUIDPipe,
  Put,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import { RawBodyRequest } from '@nestjs/common';
import type { Request, Response } from 'express';
import { AuthUser, CurrentUser } from '../auth/current-user.decorator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { SyncService } from './sync.service';

@UseGuards(JwtAuthGuard)
@Controller('sync')
export class SyncController {
  constructor(private readonly sync: SyncService) {}

  @Get('notebooks/:notebookId')
  status(
    @CurrentUser() user: AuthUser,
    @Param('notebookId', ParseUUIDPipe) notebookId: string,
  ) {
    return this.sync.getStatus(user.id, notebookId);
  }

  @Put('notebooks/:notebookId/document')
  async upload(
    @CurrentUser() user: AuthUser,
    @Param('notebookId', ParseUUIDPipe) notebookId: string,
    @Req() req: RawBodyRequest<Request>,
    @Headers('content-type') contentType?: string,
    @Headers('x-content-revision') revisionHeader?: string,
    @Headers('x-notebook-title') title?: string,
    @Headers('x-notebook-cover') coverStyle?: string,
  ) {
    const body = req.rawBody;
    const revision = revisionHeader ? Number.parseInt(revisionHeader, 10) : undefined;
    return this.sync.uploadDocument(user.id, notebookId, body ?? Buffer.alloc(0), {
      contentType: contentType?.split(';')[0]?.trim() || 'application/json',
      contentRevision: Number.isFinite(revision) ? revision : undefined,
      title: title ? decodeURIComponent(title) : undefined,
      coverStyle: coverStyle ? decodeURIComponent(coverStyle) : undefined,
    });
  }

  @Get('notebooks/:notebookId/document')
  async download(
    @CurrentUser() user: AuthUser,
    @Param('notebookId', ParseUUIDPipe) notebookId: string,
    @Res() res: Response,
  ) {
    const result = await this.sync.downloadDocument(user.id, notebookId);
    res.setHeader('Content-Type', result.contentType);
    res.setHeader('X-Content-Revision', String(result.contentRevision));
    if (result.checksumSha256) {
      res.setHeader('X-Checksum-Sha256', result.checksumSha256);
    }
    res.setHeader('X-Updated-At', result.updatedAt.toISOString());
    res.send(result.body);
  }
}
