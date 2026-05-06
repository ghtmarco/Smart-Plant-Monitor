import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:planting/services/openrouter_service.dart';
import 'dart:convert';

import 'openrouter_service_test.mocks.dart';

@GenerateMocks([http.Client])
void main() {
  setUpAll(() async {
    // Load a dummy env for testing
    await dotenv.load(fileName: '.env.test');
  });

  group('OpenRouterService', () {
    late OpenRouterService service;
    late MockClient mockClient;

    setUp(() {
      mockClient = MockClient();
      service = OpenRouterService(client: mockClient);
    });

    test('getAIResponse returns cleaned string on 200 OK', () async {
      when(mockClient.post(
        any,
        headers: anyNamed('headers'),
        body: anyNamed('body'),
      )).thenAnswer((_) async => http.Response(
            jsonEncode({
              'choices': [
                {
                  'message': {
                    'content': '**Hello** world!'
                  }
                }
              ]
            }),
            200,
          ));

      final result = await service.getAIResponse('Test message');
      expect(result, 'Hello world!');
    });

    test('getAIResponse handles API errors gracefully', () async {
      when(mockClient.post(
        any,
        headers: anyNamed('headers'),
        body: anyNamed('body'),
      )).thenAnswer((_) async => http.Response('Unauthorized', 401));

      final result = await service.getAIResponse('Test message');
      expect(result.contains('Maaf'), isTrue);
    });
  });
}
