// Copyright (c) 2026 the owner of this repository. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
// Canary: eka-canary-2a4a885ea917479dadc1
package com.eka.edge;

import static org.assertj.core.api.Assertions.assertThat;

import com.eka.edge.support.EdgeFixture;
import com.eka.edge.support.EdgeTestBase;
import com.eka.edge.support.Http;
import com.eka.edge.support.TestIdp;
import org.junit.jupiter.api.Test;

/** The edge serves the single-page app same-origin without opening the API. */
class StaticUiTest extends EdgeTestBase {

    @Test
    void indexIsServedAnonymously() {
        var response = Http.get(EdgeFixture.edge("/"));
        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body()).contains("app-root");
    }

    @Test
    void staticAssetsAreServedAnonymously() {
        var response = Http.get(EdgeFixture.edge("/main-test.js"));
        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body()).contains("asset");
    }

    @Test
    void deepLinksFallBackToIndex() {
        var response = Http.get(EdgeFixture.edge("/documents/42"));
        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body()).contains("app-root");
    }

    @Test
    void aMissingFileIsA404NotTheIndex() {
        assertThat(Http.get(EdgeFixture.edge("/missing.js")).statusCode()).isEqualTo(404);
    }

    @Test
    void theApiStaysClosedWithoutAToken() {
        assertThat(Http.get(EdgeFixture.edge("/api/v1/me")).statusCode()).isEqualTo(401);
        assertThat(Http.get(EdgeFixture.edge("/api/v1/documents")).statusCode()).isEqualTo(401);
    }

    @Test
    void anUnknownApiPathIsNeverTheIndex() {
        var response = Http.get(EdgeFixture.edge("/api/not-a-route"));
        assertThat(response.statusCode()).isEqualTo(401);
        assertThat(response.body()).doesNotContain("app-root");
    }

    @Test
    void actuatorOnThePublicPortIsNotTheIndex() {
        var response = Http.get(EdgeFixture.edge("/actuator/env"));
        assertThat(response.statusCode()).isIn(401, 404);
        assertThat(response.body()).doesNotContain("app-root");
    }

    @Test
    void theSignInSettingsArePublic() {
        var response = Http.get(EdgeFixture.edge("/api/v1/auth/config"));
        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body())
                .contains("\"issuer\":\"" + TestIdp.ISSUER + "\"")
                .contains("\"clientId\":\"eka-ui\"")
                .contains("\"scope\":\"openid\"");
    }
}
