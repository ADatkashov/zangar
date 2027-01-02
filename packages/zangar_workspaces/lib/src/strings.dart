import 'package:flutter/widgets.dart';

import 'domain.dart';

/// RU / KK / EN texts of the switcher (Russian is the fallback).
class WorkspaceStrings {
  const WorkspaceStrings._(this.title, this.hint, this.apply, this.switchAction, this.unavailable, this.retry, this.signOut,
      this.homeServices, this.beauty, this.homeServicesShort, this.beautyShort);

  final String homeServicesShort;
  final String beautyShort;

  /// The label of a domain in the header segmented control.
  String shortDomain(WorkspaceDomain domain) => switch (domain) {
        WorkspaceDomain.homeServices => homeServicesShort,
        WorkspaceDomain.beauty => beautyShort,
      };

  final String title;
  final String hint;
  final String apply;
  final String switchAction;
  final String unavailable;
  final String retry;
  final String signOut;
  final String homeServices;
  final String beauty;

  String domain(WorkspaceDomain domain) => switch (domain) {
        WorkspaceDomain.homeServices => homeServices,
        WorkspaceDomain.beauty => beauty,
      };

  static WorkspaceStrings of(BuildContext context) => forLanguage(Localizations.localeOf(context).languageCode);

  static WorkspaceStrings forLanguage(String code) => switch (code) {
        'kk' => const WorkspaceStrings._(
            'Жұмыс кеңістігі',
            'Есептік жазбаңыз қосылған бағыттар.',
            'Ауысу',
            'Ауыстыру',
            'Қолжетімді бағыттарды тексеру мүмкін болмады. Байланысты тексеріп, қайталаңыз.',
            'Қайталау',
            'Шығу',
            'Home Services · үйдегі қызметтер',
            'Beauty · сұлулық салоны',
            'Үй және жөндеу',
            'Сұлулық'),
        'en' => const WorkspaceStrings._(
            'Workspace',
            'The directions your account is connected to.',
            'Switch',
            'Change',
            'Could not check your workspaces. Check the connection and try again.',
            'Retry',
            'Sign out',
            'Home Services · at-home services',
            'Beauty · beauty salon',
            'Home & repair',
            'Beauty'),
        _ => const WorkspaceStrings._(
            'Рабочее пространство',
            'Доступны направления, к которым подключён ваш аккаунт.',
            'Переключить',
            'Сменить',
            'Не удалось проверить доступные направления. Проверьте связь и повторите.',
            'Повторить',
            'Выйти',
            'Home Services · услуги на дому',
            'Beauty · салон красоты',
            'Дом и ремонт',
            'Красота'),
      };
}
