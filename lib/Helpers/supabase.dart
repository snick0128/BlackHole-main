import 'package:supabase/supabase.dart';

class SupaBase {
  final SupabaseClient client = SupabaseClient(
    'https://vuakihfddljlzovzbdaf.supabase.co',
    'your-anon-key',
  );

  // Future<Map?> getUpdate() async {
  //   final response = await client
  //       .from('Update')
  //       .select()
  //       .order('LatestVersion')
  //       .maybeSingle();

  //   return response;
  // }

  // Future<void> updateUserDetails(
  //   String? userId,
  //   String key,
  //   dynamic value,
  // ) async {
  //   await client
  //       .from('Users')
  //       .update({key: value})
  //       .eq('id', userId);
  // }

  // Future<int> createUser(Map<String, dynamic> data) async {
  //   final response = await client
  //       .from('Users')
  //       .insert(data, returning: ReturningOption.minimal);

  //   // Response here is the inserted row(s), or an error may be thrown.
  //   // You can handle error or success status accordingly.

  //   return 200; // or return based on your logic
  // }
}
