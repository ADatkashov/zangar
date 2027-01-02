part of '../ops_screens_test.dart';

PaymentReturn manualReturn({String id = 'r1', String state = 'sent', String? disputeId, String? requestedByName}) => (
  id: id,
  intentId: 'p1',
  orderId: 'o1',
  orderNumber: 'Z-100045',
  amountTenge: 500,
  reason: 'Работа выполнена не полностью',
  state: state,
  method: state == 'requested' ? null : 'cash',
  requestedByRole: 'control',
  createdAt: _at,
  sentAt: state == 'sent' ? _at : null,
  closedAt: null,
  closedByRole: null,
  closeNote: null,
  disputeId: disputeId,
  partnerName: 'Чисто Дом',
  serviceTitle: 'Уборка',
  requestedByName: requestedByName,
);
