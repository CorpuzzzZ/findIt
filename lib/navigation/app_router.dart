import 'package:flutter/material.dart';
import '../models/item_model.dart';
import '../models/claim_model.dart';
import '../models/match_model.dart';
import '../models/message_model.dart';
import '../screens/splash/splash_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/register_success_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/auth/password_reset_sent_screen.dart';
import '../screens/notifications/notifications_screen.dart';
import '../screens/post/post_item_screen.dart';
import '../screens/user/my_posts_screen.dart';
import '../screens/items/item_details_screen.dart';
import '../screens/claims/my_claims_screen.dart';
import '../screens/claims/submit_claim_screen.dart';
import '../screens/claims/claim_details_screen.dart';
import '../screens/matches/match_details_screen.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/chat/chat_list_screen.dart';
import '../screens/admin/admin_audit_log_screen.dart';
import 'user_shell.dart';
import 'admin_shell.dart';

class AppRouter {
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String registerSuccess = '/register-success';
  static const String forgotPassword = '/forgot-password';
  static const String passwordResetSent = '/password-reset-sent';
  static const String userShell = '/user-shell';
  static const String adminShell = '/admin-shell';
  static const String adminAuditLog = '/admin-audit-log';
  static const String notifications = '/notifications';
  static const String postItem = '/post-item';
  static const String myPosts = '/my-posts';
  static const String itemDetails = '/item-details';
  static const String myClaims = '/my-claims';
  static const String submitClaim = '/submit-claim';
  static const String claimDetails = '/claim-details';
  static const String matchDetails = '/match-details';
  static const String messages = '/messages';
  static const String chat = '/chat';

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
      case login:
        return MaterialPageRoute(builder: (_) => const LoginScreen());
      case register:
        return MaterialPageRoute(builder: (_) => const RegisterScreen());
      case registerSuccess:
        return MaterialPageRoute(builder: (_) => const RegisterSuccessScreen());
      case forgotPassword:
        return MaterialPageRoute(builder: (_) => const ForgotPasswordScreen());
      case passwordResetSent:
        return MaterialPageRoute(
          builder: (_) => const PasswordResetSentScreen(),
          settings: settings,
        );
      case userShell:
        return MaterialPageRoute(builder: (_) => const UserShell());
      case adminShell:
        return MaterialPageRoute(builder: (_) => const AdminShell());
      case adminAuditLog:
        return MaterialPageRoute(builder: (_) => const AdminAuditLogScreen());
      case notifications:
        return MaterialPageRoute(builder: (_) => const NotificationsScreen());
      case postItem:
        final initialType = settings.arguments as ItemType? ?? ItemType.lost;
        return MaterialPageRoute(
          builder: (_) => PostItemScreen(initialType: initialType),
        );
      case myPosts:
        return MaterialPageRoute(builder: (_) => const MyPostsScreen());
      case itemDetails:
        final itemId = settings.arguments as String? ?? '';
        return MaterialPageRoute(
          builder: (_) => ItemDetailsScreen(itemId: itemId),
        );
      case myClaims:
        return MaterialPageRoute(builder: (_) => const MyClaimsScreen());
      case submitClaim:
        final itemArg = settings.arguments;
        if (itemArg is ItemModel) {
          return MaterialPageRoute(
            builder: (_) => SubmitClaimScreen(item: itemArg),
          );
        }
        return MaterialPageRoute(
          builder: (_) => const Scaffold(
            body: Center(child: Text('Invalid claim route arguments')),
          ),
        );
      case claimDetails:
        final args = settings.arguments;
        if (args is ClaimModel) {
          return MaterialPageRoute(
            builder: (_) => ClaimDetailsScreen(claimId: args.id, initialClaim: args),
          );
        } else if (args is String) {
          return MaterialPageRoute(
            builder: (_) => ClaimDetailsScreen(claimId: args),
          );
        }
        return MaterialPageRoute(
          builder: (_) => const Scaffold(
            body: Center(child: Text('Invalid claim details route arguments')),
          ),
        );
      case matchDetails:
        final matchArg = settings.arguments;
        if (matchArg is MatchModel) {
          return MaterialPageRoute(
            builder: (_) => MatchDetailsScreen(match: matchArg),
          );
        }
        return MaterialPageRoute(
          builder: (_) => const Scaffold(
            body: Center(child: Text('Invalid match details route arguments')),
          ),
        );
      case messages:
        return MaterialPageRoute(builder: (_) => const ChatListScreen());
      case chat:
        final chatArgs = settings.arguments;
        if (chatArgs is ChatConversationModel) {
          return MaterialPageRoute(
            builder: (_) => ChatScreen(chatId: chatArgs.id, initialConversation: chatArgs),
          );
        } else if (chatArgs is String) {
          return MaterialPageRoute(
            builder: (_) => ChatScreen(chatId: chatArgs),
          );
        }
        return MaterialPageRoute(
          builder: (_) => const Scaffold(
            body: Center(child: Text('Invalid chat route arguments')),
          ),
        );
      default:
        return MaterialPageRoute(
          builder: (_) => Scaffold(
            body: Center(
              child: Text('No route defined for ${settings.name}'),
            ),
          ),
        );
    }
  }
}
