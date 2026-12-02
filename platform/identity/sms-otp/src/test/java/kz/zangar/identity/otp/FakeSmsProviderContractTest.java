package kz.zangar.identity.otp;

import java.time.Clock;

class FakeSmsProviderContractTest extends SmsProviderContract {
    @Override SmsProvider provider() {
        return new FakeSmsProvider(new MemoryStore(Clock.systemUTC()), new OtpService.Hasher("0123456789abcdef0123456789abcdef".getBytes()));
    }
}
