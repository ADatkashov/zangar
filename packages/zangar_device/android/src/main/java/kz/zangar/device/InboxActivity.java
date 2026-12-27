package kz.zangar.device;

import android.content.Intent;

import io.flutter.embedding.android.FlutterFragmentActivity;
import io.flutter.embedding.engine.FlutterEngine;

/** A launcher shortcut is an explicit command, separate from verified HTTPS links.
 * The destination is compiled into the app. No route or order ID comes from the caller.
 * FlutterFragmentActivity also hosts the existing biometric prompt.
 */
public abstract class InboxActivity extends FlutterFragmentActivity {
    private final String inboxRoute;

    protected InboxActivity(String inboxRoute) {
        this.inboxRoute = inboxRoute;
    }

    private boolean isInbox(Intent candidate) {
        return candidate != null && candidate.getData() == null
                && (getPackageName() + ".OPEN_INBOX").equals(candidate.getAction());
    }

    @Override
    protected String getInitialRoute() {
        return isInbox(getIntent()) ? inboxRoute : super.getInitialRoute();
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        if (!isInbox(intent)) return;
        FlutterEngine engine = getFlutterEngine();
        if (engine != null) engine.getNavigationChannel().pushRouteInformation(inboxRoute);
    }
}
