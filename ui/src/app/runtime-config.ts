// Copyright (c) 2026 the owner of this repository. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
// Canary: eka-canary-2a4a885ea917479dadc1
import { AuthConfig } from './auth-mode';

/**
 * When the edge serves this app it also answers GET /api/v1/auth/config with the identity
 * provider to sign in with, so one build runs in every environment. Anything else (the dev
 * server without an edge, a core that has no such route, a network error) leaves the
 * build-time config untouched.
 */
export async function applyRuntimeConfig(
  target: AuthConfig,
  http: typeof fetch = (input, init) => fetch(input, init),
): Promise<void> {
  try {
    const response = await http('/api/v1/auth/config', {
      headers: { Accept: 'application/json' },
      signal: AbortSignal.timeout(3000),
    });
    if (!response.ok || !(response.headers.get('content-type') ?? '').includes('json')) return;
    const body = await response.json();
    if (body?.mode === 'oidc' && typeof body.issuer === 'string' && typeof body.clientId === 'string') {
      target.mode = 'oidc';
      target.issuer = body.issuer.replace(/\/+$/, '');
      target.clientId = body.clientId;
      if (typeof body.scope === 'string' && body.scope) target.scope = body.scope;
    }
  } catch {
    // keep the build-time config
  }
}
