import { Controller, Delete, Get, Headers, Post } from '@nestjs/common';
import { AuthService } from './auth.service';
import { SessionsService } from './sessions.service';

@Controller('/api/sessions')
export class SessionsController {
  constructor(
    private readonly authService: AuthService,
    private readonly sessionsService: SessionsService,
  ) {}

  @Get()
  list(@Headers('authorization') authorization?: string) {
    const user = this.authService.requireUser(authorization);
    return this.sessionsService.list(user.username);
  }

  @Post()
  create(@Headers('authorization') authorization?: string) {
    const user = this.authService.requireUser(authorization);
    return this.sessionsService.create(user.username);
  }

  @Get('/status')
  status(@Headers('authorization') authorization?: string) {
    const user = this.authService.requireUser(authorization);
    return this.sessionsService.status(user.username);
  }

  @Get('/url')
  url(@Headers('authorization') authorization?: string) {
    const user = this.authService.requireUser(authorization);
    return this.sessionsService.urls(user.username);
  }

  @Post('/wait')
  wait(@Headers('authorization') authorization?: string) {
    const user = this.authService.requireUser(authorization);
    return this.sessionsService.wait(user.username);
  }

  @Delete()
  delete(@Headers('authorization') authorization?: string) {
    const user = this.authService.requireUser(authorization);
    return this.sessionsService.delete(user.username);
  }

  @Delete('/destroy')
  destroy(@Headers('authorization') authorization?: string) {
    const user = this.authService.requireUser(authorization);
    return this.sessionsService.destroy(user.username);
  }
}
