import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_whiskrkit/flutter_whiskrkit_method_channel.dart';
import 'package:flutter_whiskrkit/survey_completion.dart';
import 'package:flutter_whiskrkit/survey_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MethodChannelFlutterWhiskrkit platform = MethodChannelFlutterWhiskrkit();
  const MethodChannel channel = MethodChannel('flutter_whiskrkit');

  final log = <MethodCall>[];

  setUp(() {
    log.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall methodCall) async {
          log.add(methodCall);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('initialize invokes the platform with apiKey and flag', () async {
    await platform.initialize('api-key-123', withMockedSurveys: true);

    expect(log, hasLength(1));
    expect(log.single.method, 'initialize');
    expect(log.single.arguments, {
      'apiKey': 'api-key-123',
      'withMockedSurveys': true,
    });
  });

  test('present invokes the platform with the survey id', () async {
    await platform.present('welcome-toast');

    expect(log.single.method, 'present');
    expect(log.single.arguments, {'surveyId': 'welcome-toast'});
  });

  test('checkAndPresent invokes the platform with the survey id', () async {
    await platform.checkAndPresent('choice-survey');

    expect(log.single.method, 'checkAndPresent');
    expect(log.single.arguments, {'surveyId': 'choice-survey'});
  });

  test('attribute calls carry their arguments', () async {
    await platform.setAttribute('plan', 'pro');
    await platform.setAttribute('plan', null);
    await platform.setAttributes({'tier': 'gold', 'beta': true});
    await platform.removeAttribute('tier');
    await platform.clearAttributes();

    expect(log.map((c) => c.method), [
      'setAttribute',
      'setAttribute',
      'setAttributes',
      'removeAttribute',
      'clearAttributes',
    ]);
    expect(log[0].arguments, {'key': 'plan', 'value': 'pro'});
    expect(log[1].arguments, {'key': 'plan', 'value': null});
    expect(log[2].arguments, {
      'attributes': {'tier': 'gold', 'beta': true},
    });
    expect(log[3].arguments, {'key': 'tier'});
  });

  group('setTheme', () {
    Future<Object?> sent(WhiskrKitTheme? theme) async {
      await platform.setTheme(theme);
      expect(log.last.method, 'setTheme');
      return (log.last.arguments as Map)['theme'];
    }

    test('sends null, and leaves out what is not set', () async {
      expect(await sent(null), isNull);
      expect(await sent(const WhiskrKitTheme()), {'light': {}, 'dark': {}});
    });

    test('sends every role and radius', () async {
      const expected = {
        'accent': 0xff010203,
        'onAccent': 0xff040506,
        'background': 0xffffffff,
        'text': 0xff070809,
        'secondaryText': 0x800a0b0c,
        'selection': 0xffff0000,
        'selectionBackground': 0xffe6e6e6,
      };
      expect(
        await sent(
          const WhiskrKitTheme(
            colors: WhiskrKitColors(
              accent: Color(0xff010203),
              onAccent: Color(0xff040506),
              background: Color(0xffffffff),
              text: Color(0xff070809),
              secondaryText: Color(0x800a0b0c),
              selection: Color(0xffff0000),
            ),
            buttonCornerRadius: 0,
            toastCornerRadius: 16.5,
          ),
        ),
        {
          'light': expected,
          'dark': expected,
          'buttonCornerRadius': 0.0,
          'toastCornerRadius': 16.5,
        },
      );
    });

    test('dark colors fall back to the light ones, not the reverse', () async {
      expect(
        await sent(
          const WhiskrKitTheme(
            colors: WhiskrKitColors(secondaryText: Color(0xff222222)),
            darkColors: WhiskrKitColors(text: Color(0xffeeeeee)),
          ),
        ),
        {
          'light': {'secondaryText': 0xff222222},
          'dark': {'secondaryText': 0xff222222, 'text': 0xffeeeeee},
        },
      );
    });

    test('derives colors per mode', () async {
      expect(
        await sent(
          const WhiskrKitTheme(
            colors: WhiskrKitColors(accent: Color(0xff0066cc)),
            darkColors: WhiskrKitColors(
              accent: Color(0xfff5c542),
              background: Color(0xff1b1b2f),
            ),
          ),
        ),
        {
          'light': {
            'accent': 0xff0066cc,
            'onAccent': 0xffffffff,
            'selection': 0xff0066cc,
          },
          'dark': {
            'accent': 0xfff5c542,
            'onAccent': 0xff000000,
            'selection': 0xfff5c542,
            'background': 0xff1b1b2f,
            'selectionBackground': 0xff323244,
          },
        },
      );
    });
  });

  group('onSurveyCompleted', () {
    Future<void> sendFromNative(Object? arguments) async {
      final data = const StandardMethodCodec().encodeMethodCall(
        MethodCall('onSurveyCompleted', arguments),
      );
      await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .handlePlatformMessage('flutter_whiskrkit', data, (_) {});
    }

    test('parses every answer type from the native map', () async {
      final next = platform.onSurveyCompleted.first;
      await sendFromNative({
        'surveyId': 's1',
        'answers': [
          {
            'questionId': 's1-q1',
            'questionType': 'scaleRating',
            'valueType': 'score',
            'value': 9,
          },
          {
            'questionId': 's1-q2',
            'questionType': 'thumbsRating',
            'valueType': 'thumbs',
            'value': false,
          },
          {
            'questionId': 's1-q3',
            'questionType': 'textualSurvey',
            'valueType': 'text',
            'value': 'Great',
          },
          {
            'questionId': 's1-q4',
            'questionType': 'multipleChoice',
            'valueType': 'choices',
            'value': ['a', 'c'],
          },
        ],
      });

      expect(
        await next,
        const SurveyCompletion(
          surveyId: 's1',
          answers: [
            SurveyAnswer(
              questionId: 's1-q1',
              questionType: SurveyQuestionType.scaleRating,
              value: ScoreValue(9),
            ),
            SurveyAnswer(
              questionId: 's1-q2',
              questionType: SurveyQuestionType.thumbsRating,
              value: ThumbsValue(isUp: false),
            ),
            SurveyAnswer(
              questionId: 's1-q3',
              questionType: SurveyQuestionType.textualSurvey,
              value: TextValue('Great'),
            ),
            SurveyAnswer(
              questionId: 's1-q4',
              questionType: SurveyQuestionType.multipleChoice,
              value: ChoicesValue(['a', 'c']),
            ),
          ],
        ),
      );
    });

    test('skips answers with an unknown question or value type', () {
      final completion = SurveyCompletion.fromMap({
        'surveyId': 's',
        'answers': [
          {
            'questionId': 'a',
            'questionType': 'futureType',
            'valueType': 'score',
            'value': 1,
          },
          {
            'questionId': 'b',
            'questionType': 'symbolRating',
            'valueType': 'futureValue',
            'value': 1,
          },
          {
            'questionId': 'c',
            'questionType': 'symbolRating',
            'valueType': 'score',
            'value': 'x',
          },
          {
            'questionId': 'd',
            'questionType': 'symbolRating',
            'valueType': 'score',
            'value': 4,
          },
        ],
      });
      expect(completion?.answers, const [
        SurveyAnswer(
          questionId: 'd',
          questionType: SurveyQuestionType.symbolRating,
          value: ScoreValue(4),
        ),
      ]);
    });

    test('ignores a map without a survey id', () {
      expect(SurveyCompletion.fromMap({'answers': []}), isNull);
    });
  });

  group('fontFamily', () {
    const manifest = [
      {
        'family': 'Raleway',
        'fonts': [
          {'asset': 'fonts/Raleway-Regular.ttf'},
          {'asset': 'fonts/Raleway-SemiBold.ttf', 'weight': 600},
          {'asset': 'fonts/Raleway-Italic.ttf', 'style': 'italic'},
        ],
      },
      {
        'family': 'packages/brand/Script',
        'fonts': [
          {'asset': 'packages/brand/Script.otf', 'style': 'italic'},
        ],
      },
    ];

    setUp(() {
      rootBundle.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', (message) async {
            final key = const StringCodec().decodeMessage(message);
            return key == 'FontManifest.json'
                ? const StringCodec().encodeMessage(jsonEncode(manifest))
                : null;
          });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMessageHandler('flutter/assets', null);
    });

    Object? sentFonts(MethodCall call) =>
        ((call.arguments as Map)['theme'] as Map)['fonts'];

    test('sends the upright files of the family', () async {
      await platform.setTheme(const WhiskrKitTheme(fontFamily: 'Raleway'));

      expect(sentFonts(log.single), [
        {'asset': 'fonts/Raleway-Regular.ttf', 'weight': 400},
        {'asset': 'fonts/Raleway-SemiBold.ttf', 'weight': 600},
      ]);
    });

    test('sends an italic-only family from a package', () async {
      await platform.setTheme(
        const WhiskrKitTheme(fontFamily: 'packages/brand/Script'),
      );

      expect(sentFonts(log.single), [
        {'asset': 'packages/brand/Script.otf', 'weight': 400},
      ]);
    });

    test('rejects a family the app does not bundle', () async {
      await expectLater(
        platform.setTheme(const WhiskrKitTheme(fontFamily: 'Helvetica')),
        throwsArgumentError,
      );
      expect(log, isEmpty);
    });

    test('a theme without a font sends none', () async {
      await platform.setTheme(const WhiskrKitTheme());

      expect(sentFonts(log.single), isNull);
    });

    test('the latest call wins while the manifest loads', () async {
      final first = platform.setTheme(
        const WhiskrKitTheme(fontFamily: 'Raleway'),
      );
      await platform.setTheme(null);
      await first;

      expect(log.single.arguments, {'theme': null});
    });
  });
}
