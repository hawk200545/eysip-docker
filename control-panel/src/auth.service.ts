import { BadRequestException, Injectable, UnauthorizedException } from '@nestjs/common';
import { randomBytes, scryptSync, timingSafeEqual } from 'crypto';

export interface User {
  id: string;
  username: string;
  passwordHash: string;
  salt: string;
  createdAt: string;
}

@Injectable()
export class AuthService {
  private readonly users = new Map<string, User>();
  private readonly tokens = new Map<string, string>();

  signup(usernameInput: string, password: string) {
    const username = this.normalizeUsername(usernameInput);
    this.validatePassword(password);

    if (this.users.has(username)) {
      throw new BadRequestException('Username already exists');
    }

    const salt = randomBytes(16).toString('hex');
    const user: User = {
      id: randomBytes(12).toString('hex'),
      username,
      salt,
      passwordHash: this.hashPassword(password, salt),
      createdAt: new Date().toISOString(),
    };

    this.users.set(username, user);
    return this.issueToken(user);
  }

  login(usernameInput: string, password: string) {
    const username = this.normalizeUsername(usernameInput);
    const user = this.users.get(username);
    if (!user || !this.verifyPassword(password, user)) {
      throw new UnauthorizedException('Invalid username or password');
    }
    return this.issueToken(user);
  }

  requireUser(authHeader?: string) {
    const token = this.readBearerToken(authHeader);
    const username = this.tokens.get(token);
    if (!username) {
      throw new UnauthorizedException('Missing or invalid token');
    }

    const user = this.users.get(username);
    if (!user) {
      throw new UnauthorizedException('User no longer exists');
    }

    return this.publicUser(user);
  }

  private issueToken(user: User) {
    const token = randomBytes(32).toString('hex');
    this.tokens.set(token, user.username);
    return {
      token,
      user: this.publicUser(user),
    };
  }

  private publicUser(user: User) {
    return {
      id: user.id,
      username: user.username,
      createdAt: user.createdAt,
    };
  }

  private normalizeUsername(usernameInput: string) {
    const username = String(usernameInput || '').trim().toLowerCase();
    if (!/^[a-z0-9]([-a-z0-9]{1,30}[a-z0-9])?$/.test(username)) {
      throw new BadRequestException(
        'Username must be 3-32 characters using lowercase letters, numbers, and hyphens',
      );
    }
    return username;
  }

  private validatePassword(password: string) {
    if (String(password || '').length < 6) {
      throw new BadRequestException('Password must be at least 6 characters');
    }
  }

  private hashPassword(password: string, salt: string) {
    return scryptSync(password, salt, 64).toString('hex');
  }

  private verifyPassword(password: string, user: User) {
    const expected = Buffer.from(user.passwordHash, 'hex');
    const actual = Buffer.from(this.hashPassword(password, user.salt), 'hex');
    return expected.length === actual.length && timingSafeEqual(expected, actual);
  }

  private readBearerToken(authHeader?: string) {
    const [scheme, token] = String(authHeader || '').split(' ');
    if (scheme !== 'Bearer' || !token) {
      throw new UnauthorizedException('Use Authorization: Bearer <token>');
    }
    return token;
  }
}
