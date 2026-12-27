import unittest

from scripts.layering_quality import analyse


def java(package, name, body='', annotation=''):
    return (f'{package}/{name}.java'.lstrip('/'),
            f'package com.zangar.svc.{package.replace("/", ".")};\n{body}\n{annotation}\nclass {name} {{}}\n')


def rules(*files):
    return sorted({finding.split(':')[0] for finding in analyse(dict(files))})


class LayeringQualityTest(unittest.TestCase):
    def test_accepts_the_target_direction(self):
        self.assertEqual([], rules(
            java('order/api/client', 'ClientOrders', 'import com.zangar.svc.order.application.Orders;'),
            java('order/application', 'Orders', 'import com.zangar.svc.order.infrastructure.OrderRepository;\n'
                 'import com.zangar.svc.order.domain.Order;', '@Service'),
            java('order/domain', 'Order'),
            java('order/infrastructure', 'OrderRepository', 'import com.zangar.svc.order.domain.Order;\n'
                 'import org.springframework.jdbc.core.simple.JdbcClient;')))

    def test_rejects_inverted_dependencies(self):
        self.assertEqual(['application', 'domain', 'infrastructure'], rules(
            java('order/api/client', 'Request'),
            java('order/application', 'Orders', 'import com.zangar.svc.order.api.client.Request;', '@Service'),
            java('order/domain', 'Order', 'import com.zangar.svc.order.application.Orders;'),
            java('order/infrastructure', 'OrderRepository', 'import com.zangar.svc.order.application.Orders;')))

    def test_controllers_do_not_skip_application_or_run_sql(self):
        self.assertEqual(['api', 'sql'], rules(
            java('order/api/pro', 'ProOrders', 'import com.zangar.svc.order.infrastructure.OrderRepository;\n'
                 'import org.springframework.jdbc.core.simple.JdbcClient;'),
            java('order/infrastructure', 'OrderRepository')))

    def test_transaction_boundaries_stay_out_of_the_api(self):
        self.assertEqual(['transaction'], rules(java('order/api/client', 'ClientOrders', annotation='@Transactional')))
        self.assertEqual(['transaction'], rules(java(
            'order/api/shared', 'Orders', annotation='@org.springframework.transaction.annotation.Transactional(readOnly = true)')))
        self.assertEqual([], rules(java('order/application', 'Orders', annotation='@Transactional')))

    def test_roles_are_isolated(self):
        self.assertEqual(['role'], rules(
            java('order/api/pro', 'ProOrders', 'import com.zangar.svc.order.api.client.ClientOrders;'),
            java('order/api/client', 'ClientOrders')))

    def test_modules_expose_only_application_and_domain_without_cycles(self):
        self.assertEqual(['cycle', 'module'], rules(
            java('order/application', 'Orders', 'import com.zangar.svc.pay.infrastructure.Ledger;'),
            java('pay/infrastructure', 'Ledger', 'import com.zangar.svc.order.domain.Order;'),
            java('order/domain', 'Order')))

    def test_every_functional_class_has_a_layer_and_wildcards_count(self):
        self.assertEqual(['placement'], rules(java('order', 'Loose')))
        self.assertEqual(['application'], rules(
            java('order/api/client', 'Request'),
            java('order/application', 'Orders', 'import com.zangar.svc.order.api.client.*;')))


if __name__ == '__main__':
    unittest.main()
