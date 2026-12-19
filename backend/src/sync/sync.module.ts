import { Module } from '@nestjs/common';
import { NotebooksModule } from '../notebooks/notebooks.module';
import { SyncController } from './sync.controller';
import { SyncService } from './sync.service';

@Module({
  imports: [NotebooksModule],
  controllers: [SyncController],
  providers: [SyncService],
})
export class SyncModule {}
