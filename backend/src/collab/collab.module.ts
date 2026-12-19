import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { NotebooksModule } from '../notebooks/notebooks.module';
import { CollabController } from './collab.controller';
import { CollabGateway } from './collab.gateway';
import { CollabRoomService } from './collab-room.service';
import { CollabService } from './collab.service';

@Module({
  imports: [
    NotebooksModule,
    JwtModule.registerAsync({
      imports: [ConfigModule],
      inject: [ConfigService],
      useFactory: (config: ConfigService) => ({
        secret: config.getOrThrow<string>('JWT_ACCESS_SECRET'),
      }),
    }),
  ],
  controllers: [CollabController],
  providers: [CollabService, CollabRoomService, CollabGateway],
  exports: [CollabService, CollabRoomService],
})
export class CollabModule {}
