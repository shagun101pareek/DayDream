import {
  Controller,
  DefaultValuePipe,
  Get,
  Param,
  ParseIntPipe,
  ParseUUIDPipe,
  Query,
  UseGuards,
} from '@nestjs/common';
import { AuthUser, CurrentUser } from '../auth/current-user.decorator';
import { JwtAuthGuard } from '../auth/jwt-auth.guard';
import { CollabRoomService } from './collab-room.service';
import { CollabService } from './collab.service';

@UseGuards(JwtAuthGuard)
@Controller('collab')
export class CollabController {
  constructor(
    private readonly collab: CollabService,
    private readonly rooms: CollabRoomService,
  ) {}

  @Get('notebooks/:notebookId')
  async status(
    @CurrentUser() user: AuthUser,
    @Param('notebookId', ParseUUIDPipe) notebookId: string,
  ) {
    const base = await this.collab.roomStatus(user.id, notebookId);
    return {
      ...base,
      connectedClients: this.rooms.roomCount(notebookId),
      peers: this.rooms.peers(notebookId),
    };
  }

  @Get('notebooks/:notebookId/ops')
  listOps(
    @CurrentUser() user: AuthUser,
    @Param('notebookId', ParseUUIDPipe) notebookId: string,
    @Query('afterSequence', new DefaultValuePipe(0), ParseIntPipe)
    afterSequence: number,
  ) {
    return this.collab.listOps(user.id, notebookId, afterSequence);
  }
}
