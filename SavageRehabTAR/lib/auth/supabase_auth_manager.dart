import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:savage_rehab_for_concussion/auth/auth_manager.dart';
import 'package:savage_rehab_for_concussion/supabase/supabase_config.dart';

class SupabaseAuthManager extends AuthManager with AnonymousSignInManager {
  @override
  Future<User?> signInAnonymously(BuildContext context) async {
    try {
      final current = SupabaseConfig.auth.currentUser;
      if (current != null) return current;
      final res = await SupabaseConfig.auth.signInAnonymously();
      return res.user;
    } catch (e) {
      debugPrint('Supabase anonymous sign-in failed: $e');
      return null;
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await SupabaseConfig.auth.signOut();
    } catch (e) {
      debugPrint('Supabase signOut failed: $e');
    }
  }

  @override
  Future<void> deleteUser(BuildContext context) async {
    // Supabase user deletion should be done server-side using service role.
    debugPrint('deleteUser not supported client-side for Supabase.');
  }

  @override
  Future<void> updateEmail({required String email, required BuildContext context}) async {
    try {
      await SupabaseConfig.auth.updateUser(UserAttributes(email: email));
    } catch (e) {
      debugPrint('Supabase updateEmail failed: $e');
    }
  }

  @override
  Future<void> resetPassword({required String email, required BuildContext context}) async {
    try {
      await SupabaseConfig.auth.resetPasswordForEmail(email);
    } catch (e) {
      debugPrint('Supabase resetPassword failed: $e');
    }
  }
}
