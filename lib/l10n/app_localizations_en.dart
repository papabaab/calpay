// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get navCashflow => 'Cashflow';

  @override
  String get navAccounts => 'Accounts';

  @override
  String get navPlan => 'Plan';

  @override
  String get navAssistant => 'Assistant';

  @override
  String get addEntry => 'Add an entry';

  @override
  String get today => 'today';

  @override
  String amountCaption(String day) {
    return 'New expense in FCFA, $day';
  }

  @override
  String get paidWith => 'Paid with';

  @override
  String get categoryOptional => 'Category, optional';

  @override
  String get deleteLastDigit => 'Delete last digit';

  @override
  String get save => 'Save';

  @override
  String get expenseSaved => 'Expense saved';

  @override
  String get saveFailed =>
      'The expense could not be saved. What you typed is kept, please try again.';

  @override
  String get back => 'Back';

  @override
  String get moneyIn => 'In';

  @override
  String get moneyOut => 'Out';

  @override
  String get loadFailed => 'These figures could not be read.';

  @override
  String get retry => 'Try again';

  @override
  String get keyLostTitle => 'Your data cannot be opened';

  @override
  String get keyLostBody =>
      'The phone no longer gives access to the key that protects your data. Calpay has not changed or erased anything. Restart the phone, then try again. If nothing changes, restore your last backup.';

  @override
  String get openFailedTitle => 'Calpay could not open';

  @override
  String get openFailedBody =>
      'Your data has not been changed. Close the app, then try again.';

  @override
  String get catToSort => 'To sort';

  @override
  String get catFood => 'Food';

  @override
  String get catTransport => 'Transport';

  @override
  String get catHousing => 'Housing';

  @override
  String get catFamily => 'Family';

  @override
  String get catBills => 'Bills';

  @override
  String get catLeisure => 'Leisure';

  @override
  String get catHealth => 'Health';

  @override
  String get catHome => 'Home';

  @override
  String get catFees => 'Fees';

  @override
  String get catSalary => 'Salary';

  @override
  String get catRefunds => 'Refunds';

  @override
  String get catOtherIncome => 'Other income';

  @override
  String get unlock => 'Unlock';

  @override
  String get unlockTitle => 'Open Calpay';

  @override
  String get unlockReason => 'To see your accounts and figures';

  @override
  String get noScreenLockTitle => 'This phone is not protected';

  @override
  String get noScreenLockBody =>
      'It has no PIN, fingerprint or face set up. Anyone who picks it up can see your accounts. Add a screen lock in the phone’s settings.';

  @override
  String get openAnyway => 'Open anyway';

  @override
  String savedAs(String amount, String category) {
    return '$amount, $category';
  }

  @override
  String get edit => 'Edit';

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get add => 'Add';

  @override
  String get archive => 'Archive';

  @override
  String get unarchive => 'Bring back';

  @override
  String get archivedSection => 'Archived';

  @override
  String get settings => 'Settings';

  @override
  String get categories => 'Categories';

  @override
  String get saveProblem =>
      'It could not be saved. What you typed is kept, try again.';

  @override
  String get available => 'Available';

  @override
  String get accountsTotal => 'All accounts';

  @override
  String get setAside => 'Set aside for goals';

  @override
  String get kindCash => 'Cash';

  @override
  String get kindMobileMoney => 'Mobile money';

  @override
  String get kindBank => 'Bank';

  @override
  String get kindCrypto => 'Crypto, value typed by hand';

  @override
  String get noAccounts => 'Create your first account to start.';

  @override
  String get transferBetween => 'Transfer between accounts';

  @override
  String get newAccount => 'New account';

  @override
  String get editAccount => 'Edit account';

  @override
  String get name => 'Name';

  @override
  String get accountKind => 'Account type';

  @override
  String get openingDate => 'Opening date';

  @override
  String get openingBalance => 'Balance on that date, in FCFA';

  @override
  String get openingHelp =>
      'What the account held that day, before any entry in Calpay.';

  @override
  String get invalidName => 'Give a name of 1 to 60 characters.';

  @override
  String get invalidBalance => 'Type a whole amount, for example 25 000.';

  @override
  String get openingFuture => 'The opening date cannot be in the future.';

  @override
  String openingAfterFirst(String day) {
    return 'There is already an entry on $day. Choose that date or an earlier one.';
  }

  @override
  String updateValueOf(String name) {
    return 'Update $name';
  }

  @override
  String get currentValue => 'Current value, in FCFA';

  @override
  String get valueHelp => 'This changes the balance, not your cashflow.';

  @override
  String get update => 'Update';

  @override
  String get addTitle => 'Add';

  @override
  String get editTitle => 'Edit entry';

  @override
  String get expense => 'Expense';

  @override
  String get income => 'Income';

  @override
  String get transfer => 'Transfer';

  @override
  String get amount => 'Amount';

  @override
  String get currency => 'Currency';

  @override
  String rateOf(String currency) {
    return '1 $currency in FCFA';
  }

  @override
  String get savedInFcfa => 'Saved in FCFA';

  @override
  String get account => 'Account';

  @override
  String get category => 'Category';

  @override
  String get fromAccount => 'From';

  @override
  String get toAccount => 'To';

  @override
  String get feeLabel => 'Fee, counted as an expense';

  @override
  String get date => 'Date';

  @override
  String get merchant => 'Shop, optional';

  @override
  String get purchaseNote => 'Type of purchase, optional';

  @override
  String get note => 'Note, optional';

  @override
  String get splitExpense => 'Split across categories';

  @override
  String get noSplit => 'A single category';

  @override
  String get splitTitle => 'Split';

  @override
  String get addPart => 'Add a part';

  @override
  String get removePart => 'Remove this part';

  @override
  String partCategory(int n) {
    return 'Category of part $n';
  }

  @override
  String partAmount(int n) {
    return 'Amount of part $n';
  }

  @override
  String splitLeft(String amount) {
    return '$amount left to assign.';
  }

  @override
  String splitOver(String amount) {
    return 'The parts exceed the total by $amount.';
  }

  @override
  String get splitOk => 'The parts match the total.';

  @override
  String get splitEmpty => 'Each part needs an amount.';

  @override
  String get sameAccount => 'Choose two different accounts.';

  @override
  String get entrySaved => 'Entry saved';

  @override
  String get entryDeleted => 'Entry deleted';

  @override
  String get cannotUndo => 'This entry could not be brought back.';

  @override
  String get entryGone => 'This entry no longer exists.';

  @override
  String get futureDate => 'The date cannot be in the future.';

  @override
  String openingTitle(String account, String day) {
    return '$account starts on $day';
  }

  @override
  String openingBody(String day) {
    return 'Its opening balance already includes everything before that date. To save this entry, make the account start on $day.';
  }

  @override
  String get openingKeeps =>
      'With the suggested amount, today’s balance does not change.';

  @override
  String get changeOpening => 'Change the opening';

  @override
  String get entries => 'Entries';

  @override
  String get allEntries => 'See all entries';

  @override
  String get all => 'All';

  @override
  String get filterByCategory => 'Filter by category';

  @override
  String spentIn(String amount) {
    return '$amount out';
  }

  @override
  String receivedIn(String amount) {
    return '$amount in';
  }

  @override
  String get noEntries => 'No entries here.';

  @override
  String get valueUpdate => 'Value update';

  @override
  String get transferFee => 'Transfer fee';

  @override
  String fromTo(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String get editTransfer => 'Edit the transfer';

  @override
  String get day => 'Day';

  @override
  String get week => 'Week';

  @override
  String get month => 'Month';

  @override
  String get year => 'Year';

  @override
  String get period => 'Period';

  @override
  String get previousPeriod => 'Previous period';

  @override
  String get nextPeriod => 'Next period';

  @override
  String get whereMoneyWent => 'Where the money went';

  @override
  String get nothingInPeriod => 'No entries in this period.';

  @override
  String barLabel(String period, String moneyIn, String moneyOut) {
    return '$period: in $moneyIn, out $moneyOut';
  }

  @override
  String get expenseCategories => 'Expenses';

  @override
  String get incomeCategories => 'Income';

  @override
  String get newCategory => 'New category';

  @override
  String get editCategory => 'Edit category';

  @override
  String get categoryRequired =>
      'Calpay always needs it: it can be renamed, not archived.';

  @override
  String periodNet(String period) {
    return '$period, net';
  }

  @override
  String get pickDay => 'Pick a date';

  @override
  String get welcomeBody =>
      'Record your spending in seconds and see where your money goes.';

  @override
  String get welcomePrivacy =>
      'Your data stays on this phone. Internet is needed to sign in, not afterwards.';

  @override
  String get continueWithGoogle => 'Continue with Google';

  @override
  String get signingIn => 'Signing in…';

  @override
  String get signInOffline =>
      'No internet access. Signing in needs it: turn on Wi-Fi or mobile data, then try again.';

  @override
  String get signInStopped => 'The sign-in was not completed. Try again.';

  @override
  String get signInFailed => 'The sign-in failed. Try again in a moment.';

  @override
  String get firstAccountsTitle => 'Your accounts today';

  @override
  String get firstAccountsHelp =>
      'Enter what you have now. Leave empty what you do not use.';

  @override
  String get firstAccountsEmpty =>
      'Fill in at least one account. Write 0 if it is empty.';

  @override
  String get total => 'Total';

  @override
  String get cashAccount => 'Cash';

  @override
  String get cryptoAccount => 'Crypto';

  @override
  String get next => 'Continue';

  @override
  String get backup => 'Backup';

  @override
  String get backupToday => 'Last backup today.';

  @override
  String get backupYesterday => 'Last backup yesterday.';

  @override
  String backupDaysAgo(int days) {
    return 'Last backup $days days ago.';
  }

  @override
  String get backupNever => 'No backup yet.';

  @override
  String get backupWhy =>
      'Without a backup, losing the phone means losing your data.';

  @override
  String get createBackup => 'Create a backup';

  @override
  String get restoreFile => 'Restore a file';

  @override
  String backupPassword(int count) {
    return 'File password, at least $count characters';
  }

  @override
  String get backupPasswordAgain => 'Repeat the password';

  @override
  String get passwordCannotBeRecovered =>
      'A forgotten password cannot be recovered.';

  @override
  String get passwordsDiffer => 'The two passwords are different.';

  @override
  String get keepPasswordSafe =>
      'Write this password down somewhere safe. If forgotten, it cannot be recovered.';

  @override
  String get chooseWhereToSave => 'Choose where to save';

  @override
  String get backupPreparing => 'Preparing the backup…';

  @override
  String get backupSaved => 'Backup saved.';

  @override
  String get autoBackup => 'Automatic backup to Google Drive';

  @override
  String get autoBackupOff => 'Never';

  @override
  String get everyDay => 'Every day';

  @override
  String get everyWeek => 'Every week';

  @override
  String get everyMonth => 'Every month';

  @override
  String get autoBackupSending => 'Sending to Google Drive…';

  @override
  String autoBackupLast(String day) {
    return 'Last sent: $day.';
  }

  @override
  String get autoBackupTurnOn => 'Turn on and send';

  @override
  String autoBackupHow(int count) {
    return 'Calpay sends a backup to your Google Drive when you open the app with internet access. Google will ask for your agreement: Calpay only sees its own files. The last $count are kept, older ones go to the bin.';
  }

  @override
  String get autoBackupPassword =>
      'Calpay keeps this password encrypted on this phone. Remember it too: without it, another phone cannot open your backups.';

  @override
  String autoBackupLate(String day) {
    return 'The automatic backup no longer goes through. Last sent: $day.';
  }

  @override
  String get driveOffline => 'No internet access. The backup was not sent.';

  @override
  String get driveNotAllowed =>
      'Google did not give access to your Drive. The backup was not sent.';

  @override
  String get driveFull => 'Your Google Drive is full. The backup was not sent.';

  @override
  String get driveFailed => 'The backup was not sent. Try again later.';

  @override
  String get backupFailed =>
      'The backup failed. Check the free space, or choose another place.';

  @override
  String get restoreInstead => 'Restore a backup';

  @override
  String get restoreTitle => 'Restore this backup?';

  @override
  String get restoreReplaces =>
      'It will replace everything in Calpay on this phone.';

  @override
  String get restoreReopens => 'Calpay will then reopen, locked.';

  @override
  String get showPassword => 'Show password';

  @override
  String get hidePassword => 'Hide password';

  @override
  String get showAmounts => 'Show amounts';

  @override
  String get hideAmounts => 'Hide amounts';

  @override
  String get amountHidden => 'Amount hidden';

  @override
  String get categoryOrderHelp =>
      'Press and hold a category, then drag it to change the order.';

  @override
  String get filePassword => 'File password';

  @override
  String get restore => 'Restore';

  @override
  String get restoring => 'Restoring…';

  @override
  String get restored => 'Backup restored.';

  @override
  String get restoreWrongPassword =>
      'Wrong password, or this file is not a Calpay backup. Nothing has changed on this phone.';

  @override
  String get restoreDamaged =>
      'This file is damaged and cannot be restored. Nothing has changed on this phone.';

  @override
  String get restoreNewer =>
      'This backup comes from a newer version of Calpay. Update the app, then try again.';

  @override
  String get restoreFailed =>
      'The restore failed. Nothing has changed on this phone.';

  @override
  String get restoreSignIn =>
      'Calpay will then reopen and ask for your Google account.';

  @override
  String get lockSetting => 'Lock';

  @override
  String get lockAtOnce => 'Immediately';

  @override
  String lockAfter(int minutes) {
    return 'After $minutes min';
  }

  @override
  String get language => 'Language';

  @override
  String get googleAccount => 'Google account';

  @override
  String get googleConnected => 'Connected';

  @override
  String get signOutKeepData => 'Sign out, without erasing the data';

  @override
  String get signOutTitle => 'Sign out?';

  @override
  String get signOutBody =>
      'Your data stays on this phone, but Calpay stays closed until you sign in again, even to add an expense. Signing in will need internet.';

  @override
  String signOutSameAccount(String email) {
    return 'You will need to come back with the same account: $email';
  }

  @override
  String get signOutOffline =>
      'You are offline. If you sign out now, you cannot open Calpay again until you have internet.';

  @override
  String get signOut => 'Sign out';

  @override
  String get signingOut => 'Signing out…';

  @override
  String get staySignedIn => 'Stay signed in';

  @override
  String get signOutFailed => 'The sign-out failed. Try again.';

  @override
  String get signedOutBody =>
      'You are signed out. Sign in with the same Google account to get back to your data.';

  @override
  String get otherAccount =>
      'The data on this phone belongs to another Google account. To use this one, first back the data up, then erase it.';

  @override
  String get pickOtherAccount => 'Choose another account';

  @override
  String get backUpThenErase => 'Back up, then erase';

  @override
  String get changeAccount => 'Change account';

  @override
  String get changeAccountBody =>
      'Back your data up first, then erase it from this phone. You can restore the file after signing in with the new account.';

  @override
  String get eraseAll => 'Erase all data';

  @override
  String get eraseTitle => 'Erase all data?';

  @override
  String get eraseBody =>
      'Your accounts, entries and receipts will be permanently erased from this phone. Backups saved elsewhere are not erased.';

  @override
  String get erase => 'Erase';

  @override
  String get erasing => 'Erasing…';

  @override
  String get keepData => 'Keep my data';

  @override
  String get eraseFailed => 'The erase could not be completed. Try again.';

  @override
  String budgetsOf(String month) {
    return 'Budgets: $month';
  }

  @override
  String get noBudgets =>
      'No budget yet. Tap a category to set an amount per month.';

  @override
  String get withoutBudget => 'Without a budget';

  @override
  String get monthlyBudget => 'Budget per month, in FCFA';

  @override
  String get invalidBudget => 'Type a whole amount, for example 25 000.';

  @override
  String averageSpent(String amount, int months) {
    return 'Average spending per month: $amount (months counted: $months).';
  }

  @override
  String get budgetFrom =>
      'This amount applies from this month on. Past months do not change.';

  @override
  String get removeBudget => 'Remove this budget';

  @override
  String budgetLeft(String amount) {
    return '$amount left.';
  }

  @override
  String get budgetSoon => 'Almost reached.';

  @override
  String get budgetUsedUp => 'Budget reached.';

  @override
  String budgetOver(String amount) {
    return 'Over by $amount.';
  }

  @override
  String budgetReached(String category, int percent) {
    return '$category: $percent% of the budget.';
  }

  @override
  String get budgetAlerts => 'Budget alerts, at 80% and 100%';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get noRecurring =>
      'Rent, subscription, salary: add what comes back, and Calpay will offer it on the right day.';

  @override
  String get addRecurring => 'Add a recurring entry';

  @override
  String get newRecurring => 'Recurring entry';

  @override
  String get editRecurring => 'Edit the recurring entry';

  @override
  String get recurringExample => 'Rent, for example';

  @override
  String get amountFcfa => 'Amount, in FCFA';

  @override
  String get comesBack => 'Comes back every';

  @override
  String get nextDate => 'Next date';

  @override
  String get recurringHelp =>
      'Nothing is recorded without your agreement. The 29th, 30th or 31st becomes the last day of shorter months.';

  @override
  String get deleteRecurring => 'Delete this recurring entry';

  @override
  String get deleteRecurringHelp =>
      'What is waiting for your answer goes too. Entries you already confirmed stay.';

  @override
  String get ruleSaved => 'Recurring entry saved';

  @override
  String get ruleDeleted => 'Recurring entry deleted';

  @override
  String get ruleGone => 'This recurring entry no longer exists.';

  @override
  String get confirm => 'Confirm';

  @override
  String get skip => 'Skip';

  @override
  String get otherAmount => 'Another amount or date';

  @override
  String get onlyThisTime => 'Only for this time.';

  @override
  String dueSince(int days, String day, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Due on $day',
      one: 'Due yesterday',
      zero: 'Due today',
    );
    return '$_temp0, with $account';
  }

  @override
  String dueIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'tomorrow',
    );
    return '$_temp0';
  }

  @override
  String dueConfirmed(String label, String amount) {
    return '$label: $amount recorded';
  }

  @override
  String dueSkipped(String label) {
    return '$label: skipped this time';
  }

  @override
  String get answerFailed =>
      'Nothing was recorded. Try again, or choose another date.';

  @override
  String get undoFailed => 'Undo failed. Try again.';

  @override
  String get reminders => 'Reminders';

  @override
  String dueOnDay(String day) {
    return 'Due $day';
  }

  @override
  String get reminderHelp =>
      'A reminder comes the day before, around 9 am. It shows the name, never the amount.';

  @override
  String get remindersOff =>
      'No reminder: Calpay’s notifications are blocked in Android’s settings.';

  @override
  String get goals => 'Savings goals';

  @override
  String get noGoals =>
      'A computer, a celebration, a trip: set an amount and a date, and Calpay works out how much to set aside each month.';

  @override
  String get addGoal => 'Add a goal';

  @override
  String get newGoal => 'Savings goal';

  @override
  String get editGoal => 'Edit the goal';

  @override
  String get goalExample => 'Computer, for example';

  @override
  String get goalAmount => 'Amount to reach, in FCFA';

  @override
  String get goalDate => 'Target date';

  @override
  String goalProgress(String saved, String target) {
    return '$saved of $target';
  }

  @override
  String goalMonthly(String amount, String month) {
    return '$amount per month until $month';
  }

  @override
  String goalLastMonth(String amount) {
    return '$amount to set aside this month';
  }

  @override
  String goalLate(String amount) {
    return 'Date passed, $amount missing';
  }

  @override
  String get goalReached => 'Goal reached';

  @override
  String get setAsideAction => 'Set aside';

  @override
  String get takeBack => 'Take back';

  @override
  String get setAsideHelp =>
      'The money stays in its account, but no longer counts as “Available”. After buying, take it back or delete the goal.';

  @override
  String goalMoved(String goal, String amount) {
    return '$goal: $amount set aside';
  }

  @override
  String goalTaken(String goal, String amount) {
    return '$goal: $amount taken back';
  }

  @override
  String takeTooMuch(String amount) {
    return 'You have only set aside $amount.';
  }

  @override
  String get deleteGoal => 'Delete this goal';

  @override
  String get deleteGoalHelp =>
      'The money set aside becomes available again. No account changes.';

  @override
  String get goalStored => 'Goal saved';

  @override
  String get goalDeleted => 'Goal deleted';

  @override
  String get goalGone => 'This goal no longer exists.';

  @override
  String get aiNoticeTitle => 'Before using AI';

  @override
  String get aiNoticeIntro =>
      'AI reads your receipts, turns your lists into entries and answers your questions. To do this, Calpay sends Google:';

  @override
  String get aiSendsText => 'the photo of the receipt, or the text you type';

  @override
  String get aiSendsNames => 'the names of your categories, accounts and goals';

  @override
  String get aiSendsTotals => 'the totals your question needs';

  @override
  String get aiNoticeFree =>
      'On the free plan, Google can use this content and people may read it.';

  @override
  String get aiNoticeRest =>
      'Your full history is never sent. Without AI, everything else works.';

  @override
  String get aiAgree => 'Agree and turn on AI';

  @override
  String get aiRefuse => 'Continue without AI';

  @override
  String get aiSetting => 'AI features';

  @override
  String get aiOff => 'AI is off. Everything else works without it.';

  @override
  String get aiTurnOn => 'Turn on AI';

  @override
  String get aiOffline => 'No internet connection. Try again once online.';

  @override
  String get aiQuota =>
      'The free requests are used up for now. Try again later.';

  @override
  String get aiUnusable => 'The AI gave no usable answer. Try again.';

  @override
  String get aiUnavailable =>
      'The AI is not answering right now. Try again later.';

  @override
  String get listIntro =>
      'Write your expenses and income in one go. AI prepares the entries, and you check them before saving.';

  @override
  String get listLabel => 'Your list';

  @override
  String get listExample => 'Lunch 2500, taxi 1500, Wave';

  @override
  String get listSend => 'Prepare the entries';

  @override
  String get listSending => 'Reading…';

  @override
  String get listNothing =>
      'No entry found. Say what it was and the amount, for example “Lunch 2500”.';

  @override
  String get reviewTitle => 'Check the list';

  @override
  String get reviewText => 'Your text';

  @override
  String get reviewIntro =>
      'Suggested by AI. Untick what you do not want to keep.';

  @override
  String get draftUnnamed => 'No name';

  @override
  String get draftType => 'Kind of entry';

  @override
  String draftKeep(String name) {
    return 'Keep $name';
  }

  @override
  String draftEdit(String name) {
    return 'Edit $name';
  }

  @override
  String draftCategoryOf(String name) {
    return 'Category for $name';
  }

  @override
  String draftAccountOf(String name) {
    return 'Account for $name';
  }

  @override
  String get draftDoubt => 'Category unclear, yours to choose.';

  @override
  String get draftKind => 'Expense or income? Use the + button for a transfer.';

  @override
  String get draftAmount => 'Enter the amount in FCFA.';

  @override
  String get draftDay => 'Choose the date.';

  @override
  String get draftAccount => 'Choose the account.';

  @override
  String draftTooEarly(String account, String day) {
    return '$account is tracked since $day. Change the date or the account.';
  }

  @override
  String get draftsIncomplete => 'Complete or untick the entries marked above.';

  @override
  String get draftsNone => 'No entry kept';

  @override
  String draftsSave(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Save $count entries',
      one: 'Save 1 entry',
    );
    return '$_temp0';
  }

  @override
  String draftsSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries saved',
      one: 'Entry saved',
    );
    return '$_temp0';
  }

  @override
  String get receipt => 'Receipt';

  @override
  String get quickList => 'Quick list';

  @override
  String get receiptPhoto => 'Receipt photo';

  @override
  String get receiptHelp =>
      'AI prepares the expense, and you check it before saving.';

  @override
  String get takePhoto => 'Take a photo';

  @override
  String get choosePhoto => 'Choose a photo';

  @override
  String get photoFailed => 'The photo could not be fetched. Try again.';

  @override
  String get photoUnreadable =>
      'This picture cannot be opened. Choose another one.';

  @override
  String get cropTitle => 'Crop';

  @override
  String get cropHint =>
      'Drag the corners to keep only the receipt. The rest is neither sent nor saved.';

  @override
  String get cropDone => 'Use this photo';

  @override
  String get receiptTitle => 'Check the receipt';

  @override
  String get receiptReading => 'Reading the receipt…';

  @override
  String get receiptByHand => 'Fill in by hand';

  @override
  String get receiptKept =>
      'The receipt is kept, and AI will read it later. You can already enter the amount.';

  @override
  String get receiptOffline => 'No internet connection.';

  @override
  String receiptTyped(String amount) {
    return 'You had entered $amount.';
  }

  @override
  String get receiptKeepMine => 'Keep what I entered';

  @override
  String get receiptGone => 'This receipt no longer exists.';

  @override
  String get eraseReceipt => 'Delete this receipt';

  @override
  String get eraseReceiptTitle => 'Delete this receipt?';

  @override
  String get eraseReceiptBody =>
      'The photo is erased for good, and no expense is saved.';

  @override
  String openReceipts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count receipts to handle',
      one: '1 receipt to handle',
    );
    return '$_temp0';
  }

  @override
  String get openReceiptsTitle => 'Receipts to handle';

  @override
  String get openReceiptsHelp =>
      'Waiting receipts are read while Calpay is open and online. Tap a receipt to check it or fill it in.';

  @override
  String get noOpenReceipts => 'No receipt to handle.';

  @override
  String get receiptQueued => 'Waiting to be read';

  @override
  String get receiptBeingRead => 'Being read…';

  @override
  String get receiptReady => 'To check';

  @override
  String get receiptFailed => 'Not read';

  @override
  String receiptTaken(String day) {
    return 'Photo from $day';
  }

  @override
  String receiptTakenTyped(String day, String amount) {
    return 'Photo from $day, $amount already entered';
  }

  @override
  String get receiptIntro =>
      'Suggested by AI. No expense is saved without you.';

  @override
  String get receiptUnreadable =>
      'AI could not read this receipt. Try again, or fill in the fields yourself.';

  @override
  String get receiptNoTotal => 'Amount not read for sure: enter it.';

  @override
  String get receiptNoDay => 'Date not read for sure: choose it.';

  @override
  String get receiptNoSplit =>
      'The items read do not add up to the total: the expense is not split.';

  @override
  String get saveExpense => 'Save the expense';

  @override
  String get erasePhoto => 'Delete the photo';

  @override
  String get erasePhotoTitle => 'Delete the receipt photo?';

  @override
  String get erasePhotoBody =>
      'The expense stays. The photo is erased for good, but your older backups still contain it.';

  @override
  String appVersion(String number) {
    return 'Version $number';
  }

  @override
  String get chatIntro =>
      'Ask a question about your money: AI chooses the figures it needs, and Calpay calculates them and shows them under the answer. You can also write your expenses, for example “Coffee 1000, parking 500”.';

  @override
  String get chatSent =>
      'Google receives your message, these totals and the names of your categories, accounts and goals, never your saved entries. The chat disappears when the app locks.';

  @override
  String get chatSide => 'What do you want to do?';

  @override
  String get chatQuestion => 'Question';

  @override
  String get chatExampleSpent => 'How much have I spent this month?';

  @override
  String get chatExampleBudgets => 'What is left on my budgets?';

  @override
  String get chatExampleGoals => 'How are my goals doing?';

  @override
  String get chatField => 'Question or list of expenses';

  @override
  String get chatSend => 'Send';

  @override
  String get chatSending => 'Calpay is looking…';

  @override
  String get chatUnusable =>
      'The AI gave no usable answer. Ask the question another way.';

  @override
  String chatByCalpay(String what) {
    return '$what, calculated by Calpay';
  }

  @override
  String get chatToday => 'Today';

  @override
  String get chatNet => 'Net';

  @override
  String chatLeft(String name) {
    return 'Left, $name';
  }

  @override
  String get chatNoBudget => 'No budget';

  @override
  String get chatNoGoal => 'No goal';

  @override
  String get chatNoAdvice =>
      'I do not give investment advice. I can show you your own figures.';

  @override
  String get chatNoChange =>
      'This cannot be done in the chat. Open an entry to correct it, and use the + button, Accounts or Plan for the rest. Here, I answer your questions and prepare your expenses and income, for example “Coffee 1000”.';

  @override
  String chatPrepared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'I prepared $count entries.',
      one: 'I prepared 1 entry.',
    );
    return '$_temp0 Nothing is saved yet.';
  }

  @override
  String chatPreparedTotal(int count, String total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'I prepared $count entries',
      one: 'I prepared 1 entry',
    );
    return '$_temp0, for $total. Nothing is saved yet.';
  }

  @override
  String chatReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Check the $count entries',
      one: 'Check the entry',
    );
    return '$_temp0';
  }

  @override
  String get chatSaved => 'Saved.';
}
