import { Injectable } from '@nestjs/common';
import type { CollabPeer } from './collab.types';

export interface RoomMember {
  clientId: string;
  userId: string;
  displayName: string;
  role: string;
  notebookId: string;
}

@Injectable()
export class CollabRoomService {
  /** notebookId → clientId → member */
  private readonly rooms = new Map<string, Map<string, RoomMember>>();
  /** clientId → notebookId */
  private readonly clientRoom = new Map<string, string>();

  join(member: RoomMember): CollabPeer[] {
    this.leave(member.clientId);

    let members = this.rooms.get(member.notebookId);
    if (!members) {
      members = new Map();
      this.rooms.set(member.notebookId, members);
    }
    members.set(member.clientId, member);
    this.clientRoom.set(member.clientId, member.notebookId);
    return this.peers(member.notebookId);
  }

  leave(clientId: string): { notebookId: string; peers: CollabPeer[] } | null {
    const notebookId = this.clientRoom.get(clientId);
    if (!notebookId) return null;

    const members = this.rooms.get(notebookId);
    members?.delete(clientId);
    this.clientRoom.delete(clientId);

    if (members && members.size === 0) {
      this.rooms.delete(notebookId);
    }

    return { notebookId, peers: this.peers(notebookId) };
  }

  getMember(clientId: string): RoomMember | undefined {
    const notebookId = this.clientRoom.get(clientId);
    if (!notebookId) return undefined;
    return this.rooms.get(notebookId)?.get(clientId);
  }

  peers(notebookId: string): CollabPeer[] {
    const members = this.rooms.get(notebookId);
    if (!members) return [];
    const byUser = new Map<string, CollabPeer>();
    for (const member of members.values()) {
      byUser.set(member.userId, {
        userId: member.userId,
        displayName: member.displayName,
        role: member.role,
      });
    }
    return [...byUser.values()];
  }

  clientIdsInRoom(notebookId: string): string[] {
    const members = this.rooms.get(notebookId);
    if (!members) return [];
    return [...members.keys()];
  }

  roomCount(notebookId: string): number {
    return this.rooms.get(notebookId)?.size ?? 0;
  }
}
