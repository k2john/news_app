import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_service.dart';
import 'token_storage.dart';

class AuthService {
  /// Example refresh-token implementation.
  /// In a real app, update the URL and JSON keys to match your backend.
  static Future<bool> refreshToken() async {
    final String? refreshToken = await TokenStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }

    final Uri url = Uri.parse('${ApiService.baseUrl}/auth/refresh');
    final http.Response response = await http.post(
      url,
      headers: <String, String>{
        'Content-Type': 'application/json',
      },
      body: jsonEncode(<String, dynamic>{
        'refreshToken': refreshToken,
      }),
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> data =
          jsonDecode(response.body) as Map<String, dynamic>;
      final String? newAccessToken = data['accessToken'] as String?;
      final String? newRefreshToken = data['refreshToken'] as String?;

      if (newAccessToken != null && newAccessToken.isNotEmpty) {
        await TokenStorage.saveTokens(
          accessToken: newAccessToken,
          refreshToken: newRefreshToken ?? refreshToken,
        );
        return true;
      }
    }
    return false;
  }
}

