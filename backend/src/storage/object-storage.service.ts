import { createHash } from 'crypto';
import { promises as fs } from 'fs';
import * as path from 'path';
import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';

export interface StoredObject {
  key: string;
  byteSize: number;
  checksumSha256: string;
  contentType: string;
}

/**
 * Local filesystem object store with S3-style keys.
 * Swap for MinIO / S3 later without changing sync controllers.
 */
@Injectable()
export class ObjectStorageService implements OnModuleInit {
  private readonly logger = new Logger(ObjectStorageService.name);
  private rootDir = '';

  constructor(private readonly config: ConfigService) {}

  async onModuleInit() {
    const configured =
      this.config.get<string>('STORAGE_ROOT') ??
      path.join(process.cwd(), 'storage');
    this.rootDir = path.resolve(configured);
    await fs.mkdir(this.rootDir, { recursive: true });
    this.logger.log(`Object storage root: ${this.rootDir}`);
  }

  async putObject(
    key: string,
    body: Buffer,
    contentType: string,
  ): Promise<StoredObject> {
    const absolute = this.resolveKey(key);
    await fs.mkdir(path.dirname(absolute), { recursive: true });
    await fs.writeFile(absolute, body);
    return {
      key,
      byteSize: body.byteLength,
      checksumSha256: createHash('sha256').update(body).digest('hex'),
      contentType,
    };
  }

  async getObject(key: string): Promise<{ body: Buffer; contentType: string } | null> {
    const absolute = this.resolveKey(key);
    try {
      const body = await fs.readFile(absolute);
      const metaPath = `${absolute}.meta.json`;
      let contentType = 'application/octet-stream';
      try {
        const meta = JSON.parse(await fs.readFile(metaPath, 'utf8')) as {
          contentType?: string;
        };
        if (meta.contentType) contentType = meta.contentType;
      } catch {
        // meta optional
      }
      return { body, contentType };
    } catch {
      return null;
    }
  }

  async putObjectWithMeta(
    key: string,
    body: Buffer,
    contentType: string,
  ): Promise<StoredObject> {
    const stored = await this.putObject(key, body, contentType);
    const absolute = this.resolveKey(key);
    await fs.writeFile(
      `${absolute}.meta.json`,
      JSON.stringify({ contentType, checksumSha256: stored.checksumSha256 }),
      'utf8',
    );
    return stored;
  }

  async deleteObject(key: string): Promise<void> {
    const absolute = this.resolveKey(key);
    await fs.rm(absolute, { force: true });
    await fs.rm(`${absolute}.meta.json`, { force: true });
  }

  private resolveKey(key: string): string {
    const normalized = key.replace(/^\/+/, '').replace(/\.\./g, '');
    const absolute = path.resolve(this.rootDir, normalized);
    if (!absolute.startsWith(this.rootDir)) {
      throw new Error('Invalid storage key');
    }
    return absolute;
  }
}
