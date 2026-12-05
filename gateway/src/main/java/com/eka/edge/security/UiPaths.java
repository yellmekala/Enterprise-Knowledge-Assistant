// Copyright (c) 2026 the owner of this repository. All rights reserved.
// SPDX-License-Identifier: LicenseRef-Proprietary. View only; see LICENSE and AI_USE_POLICY.md.
// Canary: eka-canary-2a4a885ea917479dadc1
package com.eka.edge.security;

import java.util.List;
import org.springframework.http.HttpMethod;
import org.springframework.security.web.server.util.matcher.ServerWebExchangeMatcher;

/** Which requests belong to the single-page app rather than to the API or the edge itself. */
public final class UiPaths {

    private static final List<String> RESERVED = List.of("/api", "/actuator");

    /** GET or HEAD for a path that is not under a reserved prefix. */
    public static final ServerWebExchangeMatcher MATCHER = exchange -> {
        var request = exchange.getRequest();
        boolean readOnly = HttpMethod.GET.equals(request.getMethod()) || HttpMethod.HEAD.equals(request.getMethod());
        return readOnly && isUi(request.getPath().value())
                ? ServerWebExchangeMatcher.MatchResult.match()
                : ServerWebExchangeMatcher.MatchResult.notMatch();
    };

    private UiPaths() {}

    public static boolean isUi(String path) {
        for (String reserved : RESERVED) {
            if (path.equals(reserved) || path.startsWith(reserved + "/")) {
                return false;
            }
        }
        return true;
    }

    /** A route a browser can deep-link to: no file extension in the last segment. */
    public static boolean isUiRoute(String path) {
        if (!isUi(path)) {
            return false;
        }
        String last = path.substring(path.lastIndexOf('/') + 1);
        return !last.contains(".");
    }
}
