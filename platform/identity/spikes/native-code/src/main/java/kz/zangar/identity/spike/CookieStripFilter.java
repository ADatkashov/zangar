package kz.zangar.identity.spike;

import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.container.ContainerResponseContext;
import jakarta.ws.rs.container.ContainerResponseFilter;
import jakarta.ws.rs.ext.Provider;

/** A native app has no browser session: no cookie (identity, session, auth-session) may leave the native endpoint. */
@Provider
public class CookieStripFilter implements ContainerResponseFilter {
    @Override
    public void filter(ContainerRequestContext req, ContainerResponseContext res) {
        if (req.getUriInfo().getPath(true).contains("/zangar-native-spike/")) res.getHeaders().remove("Set-Cookie");
    }
}
