import { bootstrapApplication } from '@angular/platform-browser';
import { appConfig } from './app/app.config';
import { App } from './app/app';
import { AUTH_CONFIG } from './app/auth-config';
import { applyRuntimeConfig } from './app/runtime-config';

// Ask the edge (if there is one) which identity provider to use before the app starts.
applyRuntimeConfig(AUTH_CONFIG)
  .then(() => bootstrapApplication(App, appConfig))
  .catch((err) => console.error(err));
