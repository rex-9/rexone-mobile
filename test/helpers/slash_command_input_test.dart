import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rexone_mobile/helpers/slash_command_input.helper.dart';

void main() {
  test('toggles slash command pill and strips leading slash query', () {
    final controller = TextEditingController(text: '/sum');
    final draft = '/sum'.obs;
    final selected = <String>[].obs;
    final helper = SlashCommandInputHelper(
      textController: controller,
      draft: draft,
      selectedCommands: selected,
    );

    helper.toggleCommand('/summarize', stripLeadingSlashQuery: true);
    expect(selected, ['/summarize']);
    expect(helper.cleanText, isEmpty);

    helper.setText('quarterly report');
    expect(helper.buildOutgoingPrompt(), '/summarize quarterly report');
    controller.dispose();
  });

  test('shows palette only for leading single slash token', () {
    expect(SlashCommandInputHelper.shouldShowPalette('/'), isTrue);
    expect(SlashCommandInputHelper.shouldShowPalette('/sum'), isTrue);
    expect(SlashCommandInputHelper.shouldShowPalette('/sum text'), isFalse);
    expect(SlashCommandInputHelper.shouldShowPalette('hello /sum'), isFalse);
  });
}
