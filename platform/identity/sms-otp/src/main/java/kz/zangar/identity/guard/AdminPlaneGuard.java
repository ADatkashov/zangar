package kz.zangar.identity.guard;

import jakarta.annotation.Priority;
import jakarta.ws.rs.Priorities;
import jakarta.ws.rs.container.ContainerRequestContext;
import jakarta.ws.rs.container.ContainerRequestFilter;
import jakarta.ws.rs.container.PreMatching;
import jakarta.ws.rs.core.Response;
import jakarta.ws.rs.ext.Provider;

/** Pre-matching JAX-RS filter: the admin plane answers 404 (no hint that it exists) unless the edge secret header matches. */
@Provider
@PreMatching
@Priority(Priorities.AUTHENTICATION - 1000)
public class AdminPlaneGuard implements ContainerRequestFilter {
    private static final AdminGuardPolicy POLICY = AdminGuardPolicy.fromEnv(System::getenv);

    @Override
    public void filter(ContainerRequestContext ctx) {
        String path = ctx.getUriInfo().getPath(true);
        if (!POLICY.allows(path, ctx.getHeaderString(AdminGuardPolicy.HEADER))) {
            ctx.abortWith(Response.status(Response.Status.NOT_FOUND).build());
        }
    }
}
