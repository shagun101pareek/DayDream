import { Module } from '@nestjs/common';
import { NotebooksModule } from '../notebooks/notebooks.module';
import { PagesController } from './pages.controller';
import { PagesService } from './pages.service';

@Module({
  imports: [NotebooksModule],
  controllers: [PagesController],
  providers: [PagesService],
})
export class PagesModule {}
