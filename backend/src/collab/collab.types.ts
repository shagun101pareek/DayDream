/** Platform-independent document operation (no PencilKit types). */
export type DocumentOpKind =
  | 'page.add'
  | 'page.delete'
  | 'page.reorder'
  | 'drawing.replace'
  | 'doc.meta'
  | 'presence.ping';

export interface ClientDocumentOp {
  opId: string;
  documentId: string;
  actorId?: string;
  kind: DocumentOpKind | string;
  pageId?: string | null;
  payload?: Record<string, unknown>;
  clientTime?: string;
}

export interface ServerDocumentOp {
  opId: string;
  documentId: string;
  actorId: string;
  actorDisplayName?: string;
  kind: string;
  pageId?: string | null;
  payload: Record<string, unknown>;
  sequence: number;
  createdAt: string;
}

export interface CollabPeer {
  userId: string;
  displayName: string;
  role: string;
}

export interface WsEnvelope<T = unknown> {
  event: string;
  data: T;
}
