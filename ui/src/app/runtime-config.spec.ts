// Copyright (c) 2026 the owner of this repository. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
// Canary: eka-canary-2a4a885ea917479dadc1
import { describe, expect, it } from 'vitest';
import { AuthConfig } from './auth-mode';
import { applyRuntimeConfig } from './runtime-config';

const json = (body: unknown, status = 200) =>
  (() =>
    Promise.resolve(
      new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } }),
    )) as unknown as typeof fetch;

describe('applyRuntimeConfig', () => {
  it('switches to oidc with the edge-provided issuer and client', async () => {
    const config: AuthConfig = { mode: 'api_key' };
    await applyRuntimeConfig(
      config,
      json({ mode: 'oidc', issuer: 'https://idp.example/realms/x/', clientId: 'eka-ui', scope: 'openid profile' }),
    );
    expect(config).toEqual({
      mode: 'oidc',
      issuer: 'https://idp.example/realms/x',
      clientId: 'eka-ui',
      scope: 'openid profile',
    });
  });

  it('keeps the build-time config when there is no edge', async () => {
    const config: AuthConfig = { mode: 'api_key' };
    await applyRuntimeConfig(config, json({ detail: 'not found' }, 404));
    expect(config).toEqual({ mode: 'api_key' });
  });

  it('keeps the build-time config on a network error', async () => {
    const config: AuthConfig = { mode: 'api_key' };
    await applyRuntimeConfig(config, (() => Promise.reject(new Error('down'))) as unknown as typeof fetch);
    expect(config).toEqual({ mode: 'api_key' });
  });
});
