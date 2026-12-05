// Copyright (c) 2026 the owner of this repository. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
// Canary: eka-canary-2a4a885ea917479dadc1
package com.eka.edge.web;

import com.eka.edge.config.EdgeProperties;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * The sign-in settings for the browser app, read at start-up so one UI build works in every
 * environment. Public by design: an issuer URL and a public client id are not secrets.
 */
@RestController
class AuthConfigController {

    private final EdgeProperties properties;

    AuthConfigController(EdgeProperties properties) {
        this.properties = properties;
    }

    @GetMapping("/api/v1/auth/config")
    AuthConfig config() {
        EdgeProperties.Ui ui = properties.ui();
        String issuer = ui.issuer() == null || ui.issuer().isBlank() ? properties.oidc().issuer() : ui.issuer();
        return new AuthConfig("oidc", issuer, ui.clientId(), ui.scope());
    }

    record AuthConfig(String mode, String issuer, String clientId, String scope) {}
}
