import { Body, Controller, Get, Headers, Post } from '@nestjs/common';
import { AuthService } from './auth.service';

interface AuthBody {
  username?: string;
  password?: string;
}

@Controller('/api/auth')
export class AuthController {
  constructor(private readonly authService: AuthService) {}

  @Post('/signup')
  signup(@Body() body: AuthBody) {
    return this.authService.signup(body.username || '', body.password || '');
  }

  @Post('/login')
  login(@Body() body: AuthBody) {
    return this.authService.login(body.username || '', body.password || '');
  }

  @Get('/me')
  me(@Headers('authorization') authorization?: string) {
    return { user: this.authService.requireUser(authorization) };
  }
}
