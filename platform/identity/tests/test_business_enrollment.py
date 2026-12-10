"""Run after the isolated local realm is configured with its enrollment fixture."""
import json
import unittest

import kc
from test_native_otp import post, request


class BusinessEnrollment(unittest.TestCase):
    def test_new_numbers_use_the_business_client_without_receiving_the_business_role(self):
        client = "zangar-business"
        redirect = kc.REDIRECT[client]
        native_phone = kc.new_phone()
        browser_phone = kc.new_phone()
        try:
            status, challenge, _, verifier = request(native_phone, client=client, redirect=redirect)
            self.assertEqual(200, status)
            self.assertFalse(kc.users_by_phone(native_phone))
            status, result, headers = post("verify", {"txn": challenge["txn"], "code": kc.sms_code(native_phone)})
            self.assertEqual(200, status)
            self.assertNotIn("Set-Cookie", headers)
            status, body, _ = kc.token(client, result["code"], verifier, redirect)
            self.assertEqual(200, status)
            self.assertApplicant(kc.verify(json.loads(body)["access_token"]), native_phone)

            opener, verifier, _, page, _ = kc.phone_start(client, browser_phone)
            result = kc.submit(opener, page, "code", kc.sms_code(browser_phone), client, verifier)
            self.assertTrue(result.code)
            status, body, _ = kc.token(client, result.code, verifier, redirect)
            self.assertEqual(200, status)
            self.assertApplicant(kc.verify(json.loads(body)["access_token"]), browser_phone)
        finally:
            for phone in (native_phone, browser_phone):
                for user in kc.users_by_phone(phone):
                    kc.delete_user(user)

    def assertApplicant(self, claims, phone):
        self.assertEqual("zangar-business", claims["azp"])
        self.assertIn("zangar-api", claims["aud"])
        self.assertIn("consumer", claims["roles"])
        self.assertFalse(set(claims["roles"]) & {"business", "pro", "control"})
        owners = kc.users_by_phone(phone)
        self.assertEqual(1, len(owners))
        self.assertEqual(owners[0]["id"], claims["sub"])


if __name__ == "__main__":
    unittest.main()
