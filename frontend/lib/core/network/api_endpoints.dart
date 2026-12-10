class ApiEndpoints {
  const ApiEndpoints._();

  static const String authRegister = '/api/v1/auth/register';
  static const String authLogin = '/api/v1/auth/login';
  static const String authOtpSend = '/api/v1/auth/otp/send';
  static const String authOtpVerify = '/api/v1/auth/otp/verify';
  static const String authPasswordForgot = '/api/v1/auth/password/forgot';
  static const String authPasswordForgotVerify =
      '/api/v1/auth/password/forgot/verify';
  static const String authPasswordReset = '/api/v1/auth/password/reset';
  static const String authRefreshToken = '/api/v1/auth/refresh-token';
  static const String authLogout = '/api/v1/auth/logout';

  static const String currentUser = '/api/v1/users/me';
  static const String deleteAccount = '/api/v1/users/me/delete';
  static const String profileImport = '/api/v1/users/me/import';

  static const String groups = '/api/v1/groups';
  static const String groupsJoin = '/api/v1/groups/join';
  static String group(String id) => '/api/v1/groups/$id';
  static String groupInviteRotate(String id) =>
      '/api/v1/groups/$id/invite/rotate';
  static String groupMembers(String id) => '/api/v1/groups/$id/members';
  static String groupMember(String id, String userId) =>
      '/api/v1/groups/$id/members/$userId';
  static String groupLeave(String id) => '/api/v1/groups/$id/leave';

  /// Categories of one group (docs/categories/CATEGORIES_API.md).
  static String groupCategories(String groupId) =>
      '/api/v1/groups/$groupId/categories';
  static String groupCategory(String groupId, String id) =>
      '/api/v1/groups/$groupId/categories/$id';
  static String groupCategoryAction(String groupId, String id, String action) =>
      '/api/v1/groups/$groupId/categories/$id/$action';

  /// Plans and budget allocations of one group (docs/plans/PLANS_API.md).
  static String groupPlans(String groupId) => '/api/v1/groups/$groupId/plans';
  static String groupPlansCurrent(String groupId) =>
      '/api/v1/groups/$groupId/plans/current';
  static String groupPlan(String groupId, String planId) =>
      '/api/v1/groups/$groupId/plans/$planId';
  static String groupPlanAction(String groupId, String planId, String action) =>
      '/api/v1/groups/$groupId/plans/$planId/$action';
  static String groupPlanAllocations(String groupId, String planId) =>
      '/api/v1/groups/$groupId/plans/$planId/allocations';
  static String groupPlanAllocation(
          String groupId, String planId, String categoryId) =>
      '/api/v1/groups/$groupId/plans/$planId/allocations/$categoryId';
  static String groupPlanSummary(String groupId, String planId) =>
      '/api/v1/groups/$groupId/plans/$planId/summary';

  /// The Home dashboard of one group (docs/home/HOME_API.md).
  static String groupDashboard(String groupId) =>
      '/api/v1/groups/$groupId/dashboard';

  /// Transactions (income and expense) of one group (docs/transactions/TRANSACTIONS_API.md).
  static String groupTransactions(String groupId) =>
      '/api/v1/groups/$groupId/transactions';
  static String groupTransactionsSummary(String groupId) =>
      '/api/v1/groups/$groupId/transactions/summary';
  static String groupSplits(String groupId) => '/api/v1/groups/$groupId/splits';
  static String groupRules(String groupId) => '/api/v1/groups/$groupId/rules';
  static String groupInvestments(String groupId) => '/api/v1/groups/$groupId/investments';
  static String groupLoans(String groupId) => '/api/v1/groups/$groupId/loans';
  static String groupLoan(String groupId, String id) => '/api/v1/groups/$groupId/loans/$id';
  static String groupLoanPayments(String groupId, String id) =>
      '/api/v1/groups/$groupId/loans/$id/payments';
  static const String notificationSettings = '/api/v1/users/me/notification-settings';
  static const String devices = '/api/v1/users/me/devices';
  static const String devicesRemove = '/api/v1/users/me/devices/remove';

  static String groupRecurring(String groupId) => '/api/v1/groups/$groupId/recurring';
  static String groupRecurringItem(String groupId, String id) =>
      '/api/v1/groups/$groupId/recurring/$id';
  static String groupRecurringProcess(String groupId) =>
      '/api/v1/groups/$groupId/recurring/process';
  static String groupTransaction(String groupId, String id) =>
      '/api/v1/groups/$groupId/transactions/$id';
}
