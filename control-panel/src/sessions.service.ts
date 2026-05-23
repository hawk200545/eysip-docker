import { BadRequestException, Injectable } from '@nestjs/common';
import { execFile } from 'child_process';
import { promisify } from 'util';
import { join, resolve } from 'path';

const execFileAsync = promisify(execFile);

interface SessionRecord {
  id: string;
  owner: string;
  createdAt: string;
  image: string;
}

interface ScriptResult {
  command: string;
  stdout: string;
  stderr: string;
}

@Injectable()
export class SessionsService {
  private readonly repoRoot = resolve(__dirname, '..', '..');
  private readonly scriptPath = process.env.K8S_SESSION_SCRIPT
    ? resolve(this.repoRoot, process.env.K8S_SESSION_SCRIPT)
    : join(this.repoRoot, 'k8s', 'minikube', 'session.sh');
  private readonly sessions = new Map<string, SessionRecord>();

  async create(owner: string) {
    const sessionId = this.sessionIdFor(owner);
    const existing = this.sessions.get(sessionId);
    const result = await this.runScript(['create', sessionId]);

    const session: SessionRecord =
      existing || {
        id: sessionId,
        owner,
        createdAt: new Date().toISOString(),
        image: process.env.IMAGE || 'girisangarj/main-container:latest',
      };

    this.sessions.set(sessionId, session);
    return { session, result };
  }

  async delete(owner: string) {
    const sessionId = this.sessionIdFor(owner);
    const result = await this.runScript(['delete', sessionId]);
    this.sessions.delete(sessionId);
    return {
      sessionId,
      deleted: true,
      result,
    };
  }

  async destroy(owner: string) {
    const sessionId = this.sessionIdFor(owner);
    const result = await this.runScript(['destroy', sessionId]);
    this.sessions.delete(sessionId);
    return {
      sessionId,
      destroyed: true,
      result,
    };
  }

  async status(owner: string) {
    const sessionId = this.sessionIdFor(owner);
    return {
      session: this.sessions.get(sessionId) || null,
      result: await this.runScript(['status', sessionId]),
    };
  }

  async urls(owner: string) {
    const sessionId = this.sessionIdFor(owner);
    return {
      sessionId,
      result: await this.runScript(['url', sessionId]),
    };
  }

  async wait(owner: string) {
    const sessionId = this.sessionIdFor(owner);
    return {
      sessionId,
      result: await this.runScript(['wait', sessionId]),
    };
  }

  list(owner: string) {
    const sessionId = this.sessionIdFor(owner);
    const session = this.sessions.get(sessionId);
    return {
      sessions: session ? [session] : [],
    };
  }

  private sessionIdFor(owner: string) {
    const sessionId = owner.toLowerCase().replace(/[^a-z0-9-]/g, '-');
    if (!/^[a-z0-9]([-a-z0-9]*[a-z0-9])?$/.test(sessionId)) {
      throw new BadRequestException('Unable to derive a valid Kubernetes session id');
    }
    return sessionId;
  }

  private async runScript(args: string[]): Promise<ScriptResult> {
    const command = `${this.scriptPath} ${args.join(' ')}`;
    try {
      const { stdout, stderr } = await execFileAsync(this.scriptPath, args, {
        cwd: this.repoRoot,
        env: {
          ...process.env,
          IMAGE: process.env.IMAGE || 'girisangarj/main-container:latest',
        },
        timeout: 300_000,
        maxBuffer: 1024 * 1024 * 5,
      });
      return { command, stdout, stderr };
    } catch (error) {
      const err = error as Error & { stdout?: string; stderr?: string; code?: number };
      throw new BadRequestException({
        message: 'Session command failed',
        command,
        code: err.code,
        stdout: err.stdout || '',
        stderr: err.stderr || err.message,
      });
    }
  }
}
