import { Logger } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { ConfigService } from '@nestjs/config';
import {
  ConnectedSocket,
  MessageBody,
  OnGatewayConnection,
  OnGatewayDisconnect,
  SubscribeMessage,
  WebSocketGateway,
  WebSocketServer,
} from '@nestjs/websockets';
import type { IncomingMessage } from 'http';
import type { Server } from 'ws';
import type { WebSocket } from 'ws';
import { PrismaService } from '../prisma/prisma.service';
import { CollabRoomService } from './collab-room.service';
import { CollabService } from './collab.service';
import type { ClientDocumentOp, WsEnvelope } from './collab.types';

type AuthedSocket = WebSocket & {
  id: string;
  userId?: string;
  displayName?: string;
  isAlive?: boolean;
};

@WebSocketGateway({ path: '/collab' })
export class CollabGateway implements OnGatewayConnection, OnGatewayDisconnect {
  private readonly logger = new Logger(CollabGateway.name);
  private nextClientId = 1;

  @WebSocketServer()
  server!: Server;

  constructor(
    private readonly jwt: JwtService,
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
    private readonly rooms: CollabRoomService,
    private readonly collab: CollabService,
  ) {}

  async handleConnection(client: AuthedSocket, ...args: unknown[]) {
    client.id = `c${this.nextClientId++}`;
    client.isAlive = true;

    try {
      const request = args[0] as IncomingMessage | undefined;
      const token = this.extractToken(request);
      if (!token) {
        this.send(client, 'error', { message: 'Missing access token.' });
        client.close();
        return;
      }

      const secret = this.config.getOrThrow<string>('JWT_ACCESS_SECRET');
      const payload = await this.jwt.verifyAsync<{ sub: string; email: string }>(
        token,
        { secret },
      );
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });
      if (!user) {
        this.send(client, 'error', { message: 'Unauthorized.' });
        client.close();
        return;
      }

      client.userId = user.id;
      client.displayName = user.displayName;
      this.send(client, 'connected', {
        clientId: client.id,
        userId: user.id,
        displayName: user.displayName,
      });
    } catch {
      this.send(client, 'error', { message: 'Invalid or expired token.' });
      client.close();
    }
  }

  handleDisconnect(client: AuthedSocket) {
    const left = this.rooms.leave(client.id);
    if (left) {
      this.broadcast(left.notebookId, 'peers', {
        notebookId: left.notebookId,
        peers: left.peers,
      }, client.id);
    }
  }

  @SubscribeMessage('join')
  async onJoin(
    @ConnectedSocket() client: AuthedSocket,
    @MessageBody()
    body: { notebookId?: string; afterSequence?: number },
  ) {
    if (!client.userId || !client.displayName) {
      return this.fail('Not authenticated.');
    }
    if (!body?.notebookId) {
      return this.fail('notebookId is required.');
    }

    try {
      const { role, user } = await this.collab.authorizeJoin(
        client.userId,
        body.notebookId,
      );

      const peers = this.rooms.join({
        clientId: client.id,
        userId: user.id,
        displayName: user.displayName,
        role,
        notebookId: body.notebookId,
      });

      const after = Number.isFinite(body.afterSequence)
        ? Number(body.afterSequence)
        : 0;
      const history = await this.collab.listOps(
        client.userId,
        body.notebookId,
        after,
      );

      this.broadcast(
        body.notebookId,
        'peers',
        { notebookId: body.notebookId, peers },
        client.id,
      );

      return {
        event: 'joined',
        data: {
          notebookId: body.notebookId,
          role,
          peers,
          latestSequence: history.latestSequence,
          ops: history.ops,
        },
      };
    } catch (error) {
      const message =
        error instanceof Error ? error.message : 'Failed to join room.';
      return this.fail(message);
    }
  }

  @SubscribeMessage('leave')
  onLeave(@ConnectedSocket() client: AuthedSocket) {
    const left = this.rooms.leave(client.id);
    if (left) {
      this.broadcast(left.notebookId, 'peers', {
        notebookId: left.notebookId,
        peers: left.peers,
      }, client.id);
      return {
        event: 'left',
        data: { notebookId: left.notebookId },
      };
    }
    return { event: 'left', data: { notebookId: null } };
  }

  @SubscribeMessage('op')
  async onOp(
    @ConnectedSocket() client: AuthedSocket,
    @MessageBody() body: ClientDocumentOp,
  ) {
    if (!client.userId || !client.displayName) {
      return this.fail('Not authenticated.');
    }

    const member = this.rooms.getMember(client.id);
    if (!member) {
      return this.fail('Join a collaboration room first.');
    }

    try {
      const result = await this.collab.acceptOp(
        client.userId,
        client.displayName,
        member.notebookId,
        body,
      );

      // Broadcast document ops and presence (presence is ephemeral / not persisted).
      if (!result.duplicate) {
        this.broadcast(
          member.notebookId,
          result.op.kind === 'presence.ping' ? 'presence' : 'op',
          result.op.kind === 'presence.ping'
            ? {
                userId: result.op.actorId,
                displayName: result.op.actorDisplayName,
                pageId: result.op.pageId ?? null,
                payload: result.op.payload,
              }
            : { op: result.op },
          client.id,
        );
      }

      return {
        event: 'op.ack',
        data: {
          opId: result.op.opId,
          sequence: result.op.sequence,
          duplicate: result.duplicate,
          op: result.op,
        },
      };
    } catch (error) {
      const message =
        error instanceof Error ? error.message : 'Failed to accept op.';
      return this.fail(message);
    }
  }

  @SubscribeMessage('ping')
  onPing() {
    return { event: 'pong', data: { time: new Date().toISOString() } };
  }

  private extractToken(request?: IncomingMessage): string | null {
    if (!request?.url) return null;
    try {
      const url = new URL(request.url, 'http://localhost');
      const fromQuery = url.searchParams.get('token');
      if (fromQuery) return fromQuery;
    } catch {
      // ignore malformed url
    }

    const auth = request.headers.authorization;
    if (typeof auth === 'string' && auth.startsWith('Bearer ')) {
      return auth.slice('Bearer '.length);
    }
    return null;
  }

  private send(client: WebSocket, event: string, data: unknown) {
    if (client.readyState === client.OPEN) {
      const envelope: WsEnvelope = { event, data };
      client.send(JSON.stringify(envelope));
    }
  }

  private broadcast(
    notebookId: string,
    event: string,
    data: unknown,
    exceptClientId?: string,
  ) {
    const envelope = JSON.stringify({ event, data } satisfies WsEnvelope);
    for (const clientId of this.rooms.clientIdsInRoom(notebookId)) {
      if (exceptClientId && clientId === exceptClientId) continue;
      const socket = this.findClient(clientId);
      if (socket && socket.readyState === socket.OPEN) {
        socket.send(envelope);
      }
    }
  }

  private findClient(clientId: string): AuthedSocket | undefined {
    const clients = this.server?.clients;
    if (!clients) return undefined;
    for (const client of clients) {
      const authed = client as AuthedSocket;
      if (authed.id === clientId) return authed;
    }
    return undefined;
  }

  private fail(message: string) {
    this.logger.warn(message);
    return { event: 'error', data: { message } };
  }
}
