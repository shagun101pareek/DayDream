import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  ParseUUIDPipe,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import { AuthUser, CurrentUser } from '../auth/current-user.decorator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CreatePageDto, UpdatePageDto } from './dto/page.dto';
import { PagesService } from './pages.service';

@UseGuards(JwtAuthGuard)
@Controller()
export class PagesController {
  constructor(private readonly pages: PagesService) {}

  @Get('notebooks/:notebookId/pages')
  list(
    @CurrentUser() user: AuthUser,
    @Param('notebookId', ParseUUIDPipe) notebookId: string,
  ) {
    return this.pages.list(user.id, notebookId);
  }

  @Post('notebooks/:notebookId/pages')
  create(
    @CurrentUser() user: AuthUser,
    @Param('notebookId', ParseUUIDPipe) notebookId: string,
    @Body() dto: CreatePageDto,
  ) {
    return this.pages.create(user.id, notebookId, dto);
  }

  @Patch('pages/:id')
  update(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() dto: UpdatePageDto,
  ) {
    return this.pages.update(user.id, id, dto);
  }

  @Delete('pages/:id')
  remove(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
  ) {
    return this.pages.remove(user.id, id);
  }
}
