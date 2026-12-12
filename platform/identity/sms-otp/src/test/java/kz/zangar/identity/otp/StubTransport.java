package kz.zangar.identity.otp;

import java.io.IOException;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.List;
import java.util.Map;

/** Scripted {@link VendorHttp.Transport}: records every request, replays queued results (or throws queued failures). */
final class StubTransport implements VendorHttp.Transport {
    record Call(String url, String contentType, String body, Map<String, String> headers) {}

    final List<Call> calls = new ArrayList<>();
    private final Deque<Object> script = new ArrayDeque<>();

    StubTransport respond(int status, String body) { script.add(new VendorHttp.Result(status, body)); return this; }
    StubTransport fail(IOException e) { script.add(e); return this; }

    @Override public VendorHttp.Result post(String url, String contentType, String body, Map<String, String> headers)
            throws IOException, InterruptedException {
        calls.add(new Call(url, contentType, body, headers));
        Object next = script.poll();
        if (next instanceof IOException io) throw io;
        if (next instanceof VendorHttp.Result r) return r;
        return new VendorHttp.Result(201, "{\"id\":1043,\"status\":\"sent\"}");
    }
}
