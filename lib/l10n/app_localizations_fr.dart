// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get navCashflow => 'Cashflow';

  @override
  String get navAccounts => 'Comptes';

  @override
  String get navPlan => 'Prévoir';

  @override
  String get navAssistant => 'Assistant';

  @override
  String get addEntry => 'Ajouter une écriture';

  @override
  String get today => 'aujourd’hui';

  @override
  String amountCaption(String day) {
    return 'Nouvelle dépense en FCFA, $day';
  }

  @override
  String get paidWith => 'Payé avec';

  @override
  String get categoryOptional => 'Catégorie, facultative';

  @override
  String get deleteLastDigit => 'Effacer le dernier chiffre';

  @override
  String get save => 'Enregistrer';

  @override
  String get expenseSaved => 'Dépense enregistrée';

  @override
  String get saveFailed =>
      'La dépense n’a pas pu être enregistrée. Votre saisie est conservée, réessayez.';

  @override
  String get back => 'Retour';

  @override
  String get moneyIn => 'Entrées';

  @override
  String get moneyOut => 'Sorties';

  @override
  String get loadFailed => 'Ces chiffres n’ont pas pu être lus.';

  @override
  String get retry => 'Réessayer';

  @override
  String get keyLostTitle => 'Vos données ne peuvent pas être ouvertes';

  @override
  String get keyLostBody =>
      'Le téléphone ne donne plus accès à la clé qui protège vos données. Calpay n’a rien modifié ni effacé. Redémarrez le téléphone, puis réessayez. Si rien ne change, restaurez votre dernière sauvegarde.';

  @override
  String get openFailedTitle => 'Calpay n’a pas pu s’ouvrir';

  @override
  String get openFailedBody =>
      'Vos données n’ont pas été modifiées. Fermez l’app, puis réessayez.';

  @override
  String get catToSort => 'À classer';

  @override
  String get catFood => 'Alimentation';

  @override
  String get catTransport => 'Transport';

  @override
  String get catHousing => 'Logement';

  @override
  String get catFamily => 'Famille';

  @override
  String get catBills => 'Factures';

  @override
  String get catLeisure => 'Loisirs';

  @override
  String get catHealth => 'Santé';

  @override
  String get catHome => 'Maison';

  @override
  String get catFees => 'Frais';

  @override
  String get catSalary => 'Salaire';

  @override
  String get catRefunds => 'Remboursements';

  @override
  String get catOtherIncome => 'Autres revenus';

  @override
  String get unlock => 'Déverrouiller';

  @override
  String get unlockTitle => 'Ouvrir Calpay';

  @override
  String get unlockReason => 'Pour voir vos comptes et vos chiffres';

  @override
  String get noScreenLockTitle => 'Ce téléphone n’est pas protégé';

  @override
  String get noScreenLockBody =>
      'Il n’a ni code, ni empreinte, ni visage enregistré. Toute personne qui le prend en main peut voir vos comptes. Ajoutez un verrouillage d’écran dans les réglages du téléphone.';

  @override
  String get openAnyway => 'Ouvrir quand même';

  @override
  String savedAs(String amount, String category) {
    return '$amount, $category';
  }

  @override
  String get edit => 'Modifier';

  @override
  String get delete => 'Supprimer';

  @override
  String get cancel => 'Annuler';

  @override
  String get add => 'Ajouter';

  @override
  String get archive => 'Archiver';

  @override
  String get unarchive => 'Réactiver';

  @override
  String get archivedSection => 'Archivés';

  @override
  String get settings => 'Réglages';

  @override
  String get categories => 'Catégories';

  @override
  String get saveProblem =>
      'L’enregistrement a échoué. Votre saisie est conservée, réessayez.';

  @override
  String get available => 'Disponible';

  @override
  String get accountsTotal => 'Total des comptes';

  @override
  String get setAside => 'Réservé aux objectifs';

  @override
  String get kindCash => 'Argent liquide';

  @override
  String get kindMobileMoney => 'Mobile money';

  @override
  String get kindBank => 'Banque';

  @override
  String get kindCrypto => 'Crypto, valeur saisie à la main';

  @override
  String get noAccounts => 'Créez votre premier compte pour commencer.';

  @override
  String get transferBetween => 'Virement entre comptes';

  @override
  String get newAccount => 'Nouveau compte';

  @override
  String get editAccount => 'Modifier le compte';

  @override
  String get name => 'Nom';

  @override
  String get accountKind => 'Type de compte';

  @override
  String get openingDate => 'Date d’ouverture';

  @override
  String get openingBalance => 'Solde à cette date, en FCFA';

  @override
  String get openingHelp =>
      'Ce que contenait le compte ce jour-là, avant toute écriture dans Calpay.';

  @override
  String get invalidName => 'Donnez un nom de 1 à 60 caractères.';

  @override
  String get invalidBalance => 'Écrivez un montant entier, par exemple 25 000.';

  @override
  String get openingFuture =>
      'La date d’ouverture ne peut pas être dans le futur.';

  @override
  String openingAfterFirst(String day) {
    return 'Une écriture existe déjà le $day. Choisissez cette date ou une date plus ancienne.';
  }

  @override
  String updateValueOf(String name) {
    return 'Mettre à jour $name';
  }

  @override
  String get currentValue => 'Valeur actuelle, en FCFA';

  @override
  String get valueHelp =>
      'Cette mise à jour change le solde, pas votre cashflow.';

  @override
  String get update => 'Mettre à jour';

  @override
  String get addTitle => 'Ajouter';

  @override
  String get editTitle => 'Modifier l’écriture';

  @override
  String get expense => 'Dépense';

  @override
  String get income => 'Revenu';

  @override
  String get transfer => 'Virement';

  @override
  String get amount => 'Montant';

  @override
  String get currency => 'Devise';

  @override
  String rateOf(String currency) {
    return '1 $currency en FCFA';
  }

  @override
  String get savedInFcfa => 'Enregistré en FCFA';

  @override
  String get account => 'Compte';

  @override
  String get category => 'Catégorie';

  @override
  String get fromAccount => 'De';

  @override
  String get toAccount => 'Vers';

  @override
  String get feeLabel => 'Frais, comptés comme une dépense';

  @override
  String get date => 'Date';

  @override
  String get merchant => 'Commerce, facultatif';

  @override
  String get purchaseNote => 'Type d’achat, facultatif';

  @override
  String get note => 'Note, facultative';

  @override
  String get splitExpense => 'Répartir sur plusieurs catégories';

  @override
  String get noSplit => 'Une seule catégorie';

  @override
  String get splitTitle => 'Répartition';

  @override
  String get addPart => 'Ajouter une part';

  @override
  String get removePart => 'Retirer cette part';

  @override
  String partCategory(int n) {
    return 'Catégorie de la part $n';
  }

  @override
  String partAmount(int n) {
    return 'Montant de la part $n';
  }

  @override
  String splitLeft(String amount) {
    return 'Il reste $amount à répartir.';
  }

  @override
  String splitOver(String amount) {
    return 'La répartition dépasse le total de $amount.';
  }

  @override
  String get splitOk => 'La répartition correspond au total.';

  @override
  String get splitEmpty => 'Chaque part doit avoir un montant.';

  @override
  String get sameAccount => 'Choisissez deux comptes différents.';

  @override
  String get entrySaved => 'Écriture enregistrée';

  @override
  String get entryDeleted => 'Écriture supprimée';

  @override
  String get cannotUndo => 'Cette écriture n’a pas pu être rétablie.';

  @override
  String get entryGone => 'Cette écriture n’existe plus.';

  @override
  String get futureDate => 'La date ne peut pas être dans le futur.';

  @override
  String openingTitle(String account, String day) {
    return '$account commence le $day';
  }

  @override
  String openingBody(String day) {
    return 'Son solde d’ouverture compte déjà tout ce qui s’est passé avant cette date. Pour enregistrer l’écriture, faites commencer le compte le $day.';
  }

  @override
  String get openingKeeps =>
      'Avec le montant proposé, le solde d’aujourd’hui ne change pas.';

  @override
  String get changeOpening => 'Changer l’ouverture';

  @override
  String get entries => 'Écritures';

  @override
  String get allEntries => 'Voir toutes les écritures';

  @override
  String get all => 'Toutes';

  @override
  String get filterByCategory => 'Filtrer par catégorie';

  @override
  String spentIn(String amount) {
    return '$amount de sorties';
  }

  @override
  String receivedIn(String amount) {
    return '$amount d’entrées';
  }

  @override
  String get noEntries => 'Aucune écriture ici.';

  @override
  String get valueUpdate => 'Mise à jour de valeur';

  @override
  String get transferFee => 'Frais de virement';

  @override
  String fromTo(String from, String to) {
    return 'De $from vers $to';
  }

  @override
  String get editTransfer => 'Modifier le virement';

  @override
  String get day => 'Jour';

  @override
  String get week => 'Semaine';

  @override
  String get month => 'Mois';

  @override
  String get year => 'Année';

  @override
  String get period => 'Période';

  @override
  String get previousPeriod => 'Période précédente';

  @override
  String get nextPeriod => 'Période suivante';

  @override
  String get whereMoneyWent => 'Où est passé l’argent';

  @override
  String get nothingInPeriod => 'Aucune écriture sur cette période.';

  @override
  String barLabel(String period, String moneyIn, String moneyOut) {
    return '$period : entrées $moneyIn, sorties $moneyOut';
  }

  @override
  String get expenseCategories => 'Dépenses';

  @override
  String get incomeCategories => 'Revenus';

  @override
  String get newCategory => 'Nouvelle catégorie';

  @override
  String get editCategory => 'Modifier la catégorie';

  @override
  String get categoryRequired =>
      'Calpay s’en sert toujours : elle peut changer de nom, pas être archivée.';

  @override
  String periodNet(String period) {
    return '$period, solde net';
  }

  @override
  String get pickDay => 'Choisir une date';

  @override
  String get welcomeBody =>
      'Notez vos dépenses en quelques secondes et voyez où passe votre argent.';

  @override
  String get welcomePrivacy =>
      'Vos données restent sur ce téléphone. Internet est nécessaire pour vous connecter, plus ensuite.';

  @override
  String get continueWithGoogle => 'Continuer avec Google';

  @override
  String get signingIn => 'Connexion en cours…';

  @override
  String get signInOffline =>
      'Pas d’accès à Internet. La connexion en a besoin : activez le Wi-Fi ou les données mobiles, puis réessayez.';

  @override
  String get signInStopped => 'La connexion n’est pas terminée. Réessayez.';

  @override
  String get signInFailed => 'La connexion a échoué. Réessayez dans un moment.';

  @override
  String get firstAccountsTitle => 'Vos comptes aujourd’hui';

  @override
  String get firstAccountsHelp =>
      'Indiquez ce que vous avez maintenant. Laissez vide ce que vous n’utilisez pas.';

  @override
  String get firstAccountsEmpty =>
      'Remplissez au moins un compte. Écrivez 0 s’il est vide.';

  @override
  String get total => 'Total';

  @override
  String get cashAccount => 'Espèces';

  @override
  String get cryptoAccount => 'Crypto';

  @override
  String get next => 'Continuer';

  @override
  String get backup => 'Sauvegarde';

  @override
  String get backupToday => 'Dernière sauvegarde aujourd’hui.';

  @override
  String get backupYesterday => 'Dernière sauvegarde hier.';

  @override
  String backupDaysAgo(int days) {
    return 'Dernière sauvegarde il y a $days jours.';
  }

  @override
  String get backupNever => 'Aucune sauvegarde pour le moment.';

  @override
  String get backupWhy =>
      'Sans sauvegarde, perdre le téléphone, c’est perdre vos données.';

  @override
  String get createBackup => 'Créer une sauvegarde';

  @override
  String get restoreFile => 'Restaurer un fichier';

  @override
  String backupPassword(int count) {
    return 'Mot de passe du fichier, $count caractères minimum';
  }

  @override
  String get backupPasswordAgain => 'Répétez le mot de passe';

  @override
  String get passwordCannotBeRecovered =>
      'Un mot de passe oublié ne peut pas être récupéré.';

  @override
  String get passwordsDiffer => 'Les deux mots de passe sont différents.';

  @override
  String get keepPasswordSafe =>
      'Notez ce mot de passe en lieu sûr. Oublié, il ne peut pas être récupéré.';

  @override
  String get chooseWhereToSave => 'Choisir où enregistrer';

  @override
  String get backupPreparing => 'Préparation de la sauvegarde…';

  @override
  String get backupSaved => 'Sauvegarde enregistrée.';

  @override
  String get autoBackup => 'Sauvegarde automatique sur Google Drive';

  @override
  String get autoBackupOff => 'Jamais';

  @override
  String get everyDay => 'Chaque jour';

  @override
  String get everyWeek => 'Chaque semaine';

  @override
  String get everyMonth => 'Chaque mois';

  @override
  String get autoBackupSending => 'Envoi vers Google Drive…';

  @override
  String autoBackupLast(String day) {
    return 'Dernier envoi : $day.';
  }

  @override
  String get autoBackupTurnOn => 'Activer et envoyer';

  @override
  String autoBackupHow(int count) {
    return 'Calpay envoie une sauvegarde dans votre Google Drive, quand vous ouvrez l’app et qu’il y a Internet. Google va vous demander votre accord : Calpay ne voit que ses propres fichiers. Les $count dernières sont gardées, les plus anciennes vont à la corbeille.';
  }

  @override
  String get autoBackupPassword =>
      'Calpay garde ce mot de passe chiffré sur ce téléphone. Retenez-le aussi : sans lui, un autre téléphone ne pourra pas ouvrir vos sauvegardes.';

  @override
  String autoBackupLate(String day) {
    return 'La sauvegarde automatique ne passe plus. Dernier envoi : $day.';
  }

  @override
  String get driveOffline =>
      'Pas d’accès à Internet. La sauvegarde n’est pas partie.';

  @override
  String get driveNotAllowed =>
      'Google n’a pas donné accès à votre Drive. La sauvegarde n’est pas partie.';

  @override
  String get driveFull =>
      'Votre Google Drive est plein. La sauvegarde n’est pas partie.';

  @override
  String get driveFailed =>
      'La sauvegarde n’est pas partie. Réessayez plus tard.';

  @override
  String get backupFailed =>
      'La sauvegarde a échoué. Vérifiez l’espace libre, ou choisissez un autre endroit.';

  @override
  String get restoreInstead => 'Restaurer une sauvegarde';

  @override
  String get restoreTitle => 'Restaurer cette sauvegarde ?';

  @override
  String get restoreReplaces =>
      'Elle remplacera tout ce que contient Calpay sur ce téléphone.';

  @override
  String get restoreReopens => 'Calpay se rouvrira ensuite, verrouillé.';

  @override
  String get showPassword => 'Afficher le mot de passe';

  @override
  String get hidePassword => 'Masquer le mot de passe';

  @override
  String get showAmounts => 'Afficher les montants';

  @override
  String get hideAmounts => 'Masquer les montants';

  @override
  String get amountHidden => 'Montant masqué';

  @override
  String get categoryOrderHelp =>
      'Appuyez longuement sur une catégorie, puis glissez-la pour changer l’ordre.';

  @override
  String get filePassword => 'Mot de passe du fichier';

  @override
  String get restore => 'Restaurer';

  @override
  String get restoring => 'Restauration en cours…';

  @override
  String get restored => 'Sauvegarde restaurée.';

  @override
  String get restoreWrongPassword =>
      'Mot de passe incorrect, ou ce fichier n’est pas une sauvegarde de Calpay. Rien n’a changé sur ce téléphone.';

  @override
  String get restoreDamaged =>
      'Ce fichier est abîmé et ne peut pas être restauré. Rien n’a changé sur ce téléphone.';

  @override
  String get restoreNewer =>
      'Cette sauvegarde vient d’une version plus récente de Calpay. Mettez l’app à jour, puis réessayez.';

  @override
  String get restoreFailed =>
      'La restauration a échoué. Rien n’a changé sur ce téléphone.';

  @override
  String get restoreSignIn =>
      'Calpay se rouvrira ensuite et demandera votre compte Google.';

  @override
  String get lockSetting => 'Verrouillage';

  @override
  String get lockAtOnce => 'Immédiatement';

  @override
  String lockAfter(int minutes) {
    return 'Après $minutes min';
  }

  @override
  String get language => 'Langue';

  @override
  String get googleAccount => 'Compte Google';

  @override
  String get googleConnected => 'Connecté';

  @override
  String get signOutKeepData => 'Se déconnecter, sans effacer les données';

  @override
  String get signOutTitle => 'Se déconnecter ?';

  @override
  String get signOutBody =>
      'Vos données restent sur ce téléphone, mais Calpay reste fermé jusqu’à votre prochaine connexion, même pour noter une dépense. Cette connexion demandera Internet.';

  @override
  String signOutSameAccount(String email) {
    return 'Vous devrez revenir avec le même compte : $email';
  }

  @override
  String get signOutOffline =>
      'Vous êtes hors ligne. Si vous vous déconnectez maintenant, vous ne pourrez pas rouvrir Calpay avant d’avoir retrouvé Internet.';

  @override
  String get signOut => 'Se déconnecter';

  @override
  String get signingOut => 'Déconnexion…';

  @override
  String get staySignedIn => 'Rester connecté';

  @override
  String get signOutFailed => 'La déconnexion a échoué. Réessayez.';

  @override
  String get signedOutBody =>
      'Vous êtes déconnecté. Connectez-vous avec le même compte Google pour retrouver vos données.';

  @override
  String get otherAccount =>
      'Les données de ce téléphone appartiennent à un autre compte Google. Pour utiliser celui-ci, il faut d’abord les sauvegarder, puis les effacer.';

  @override
  String get pickOtherAccount => 'Choisir un autre compte';

  @override
  String get backUpThenErase => 'Sauvegarder puis effacer';

  @override
  String get changeAccount => 'Changer de compte';

  @override
  String get changeAccountBody =>
      'Sauvegardez d’abord vos données, puis effacez-les de ce téléphone. Vous pourrez restaurer le fichier après vous être connecté avec le nouveau compte.';

  @override
  String get eraseAll => 'Effacer toutes les données';

  @override
  String get eraseTitle => 'Effacer toutes les données ?';

  @override
  String get eraseBody =>
      'Vos comptes, vos écritures et vos reçus seront effacés définitivement de ce téléphone. Les sauvegardes enregistrées ailleurs ne sont pas effacées.';

  @override
  String get erase => 'Effacer';

  @override
  String get erasing => 'Effacement…';

  @override
  String get keepData => 'Garder mes données';

  @override
  String get eraseFailed => 'L’effacement n’a pas pu se terminer. Réessayez.';

  @override
  String budgetsOf(String month) {
    return 'Budgets : $month';
  }

  @override
  String get noBudgets =>
      'Aucun budget pour l’instant. Touchez une catégorie pour fixer un montant par mois.';

  @override
  String get withoutBudget => 'Sans budget';

  @override
  String get monthlyBudget => 'Budget par mois, en FCFA';

  @override
  String get invalidBudget => 'Tapez un montant entier, par exemple 25 000.';

  @override
  String averageSpent(String amount, int months) {
    return 'Dépense moyenne par mois : $amount (mois comptés : $months).';
  }

  @override
  String get budgetFrom =>
      'Ce montant vaut dès ce mois-ci. Les mois passés ne changent pas.';

  @override
  String get removeBudget => 'Retirer ce budget';

  @override
  String budgetLeft(String amount) {
    return 'Il reste $amount.';
  }

  @override
  String get budgetSoon => 'Bientôt atteint.';

  @override
  String get budgetUsedUp => 'Budget atteint.';

  @override
  String budgetOver(String amount) {
    return 'Dépassé de $amount.';
  }

  @override
  String budgetReached(String category, int percent) {
    return '$category : $percent % du budget.';
  }

  @override
  String get budgetAlerts => 'Alertes de budget, à 80 % et 100 %';

  @override
  String get upcoming => 'À venir';

  @override
  String get noRecurring =>
      'Loyer, abonnement, salaire : ajoutez ce qui revient, Calpay vous le proposera à la bonne date.';

  @override
  String get addRecurring => 'Ajouter une saisie récurrente';

  @override
  String get newRecurring => 'Saisie récurrente';

  @override
  String get editRecurring => 'Modifier la saisie récurrente';

  @override
  String get recurringExample => 'Loyer, par exemple';

  @override
  String get amountFcfa => 'Montant, en FCFA';

  @override
  String get comesBack => 'Revient chaque';

  @override
  String get nextDate => 'Prochaine date';

  @override
  String get recurringHelp =>
      'Rien n’est enregistré sans votre accord. Le 29, le 30 ou le 31 devient le dernier jour des mois plus courts.';

  @override
  String get deleteRecurring => 'Supprimer cette saisie récurrente';

  @override
  String get deleteRecurringHelp =>
      'Ce qui attend votre réponse disparaît aussi. Les écritures déjà confirmées restent.';

  @override
  String get ruleSaved => 'Saisie récurrente enregistrée';

  @override
  String get ruleDeleted => 'Saisie récurrente supprimée';

  @override
  String get ruleGone => 'Cette saisie récurrente n’existe plus.';

  @override
  String get confirm => 'Confirmer';

  @override
  String get skip => 'Ignorer';

  @override
  String get otherAmount => 'Autre montant ou autre date';

  @override
  String get onlyThisTime => 'Seulement pour cette fois.';

  @override
  String dueSince(int days, String day, String account) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Prévu le $day',
      one: 'Prévu hier',
      zero: 'Prévu aujourd’hui',
    );
    return '$_temp0, avec $account';
  }

  @override
  String dueIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'dans $days jours',
      one: 'demain',
    );
    return '$_temp0';
  }

  @override
  String dueConfirmed(String label, String amount) {
    return '$label : $amount enregistrés';
  }

  @override
  String dueSkipped(String label) {
    return '$label : ignoré cette fois';
  }

  @override
  String get answerFailed =>
      'Rien n’a été enregistré. Réessayez, ou choisissez une autre date.';

  @override
  String get undoFailed => 'L’annulation a échoué. Réessayez.';

  @override
  String get reminders => 'Rappels';

  @override
  String dueOnDay(String day) {
    return 'Prévu $day';
  }

  @override
  String get reminderHelp =>
      'Un rappel arrive la veille, vers 9 h. Il montre le nom, jamais le montant.';

  @override
  String get remindersOff =>
      'Pas de rappel : les notifications de Calpay sont bloquées dans les réglages d’Android.';

  @override
  String get goals => 'Objectifs d’épargne';

  @override
  String get noGoals =>
      'Un ordinateur, une fête, un voyage : fixez un montant et une date, Calpay calcule combien réserver chaque mois.';

  @override
  String get addGoal => 'Ajouter un objectif';

  @override
  String get newGoal => 'Objectif d’épargne';

  @override
  String get editGoal => 'Modifier l’objectif';

  @override
  String get goalExample => 'Ordinateur, par exemple';

  @override
  String get goalAmount => 'Montant à atteindre, en FCFA';

  @override
  String get goalDate => 'Date visée';

  @override
  String goalProgress(String saved, String target) {
    return '$saved sur $target';
  }

  @override
  String goalMonthly(String amount, String month) {
    return '$amount par mois jusqu’en $month';
  }

  @override
  String goalLastMonth(String amount) {
    return '$amount à réserver ce mois-ci';
  }

  @override
  String goalLate(String amount) {
    return 'Date passée, il manque $amount';
  }

  @override
  String get goalReached => 'Objectif atteint';

  @override
  String get setAsideAction => 'Réserver';

  @override
  String get takeBack => 'Reprendre';

  @override
  String get setAsideHelp =>
      'L’argent reste sur son compte, mais ne compte plus dans « Disponible ». Après l’achat, reprenez-le ou supprimez l’objectif.';

  @override
  String goalMoved(String goal, String amount) {
    return '$goal : $amount réservés';
  }

  @override
  String goalTaken(String goal, String amount) {
    return '$goal : $amount repris';
  }

  @override
  String takeTooMuch(String amount) {
    return 'Vous n’avez réservé que $amount.';
  }

  @override
  String get deleteGoal => 'Supprimer cet objectif';

  @override
  String get deleteGoalHelp =>
      'L’argent réservé redevient disponible. Aucun compte ne change.';

  @override
  String get goalStored => 'Objectif enregistré';

  @override
  String get goalDeleted => 'Objectif supprimé';

  @override
  String get goalGone => 'Cet objectif n’existe plus.';

  @override
  String get aiNoticeTitle => 'Avant d’utiliser l’IA';

  @override
  String get aiNoticeIntro =>
      'L’IA lit vos reçus, transforme vos listes en écritures et répond à vos questions. Pour cela, Calpay envoie à Google :';

  @override
  String get aiSendsText => 'la photo du reçu ou le texte que vous tapez';

  @override
  String get aiSendsNames =>
      'le nom de vos catégories, de vos comptes et de vos objectifs';

  @override
  String get aiSendsTotals => 'les totaux utiles à votre question';

  @override
  String get aiNoticeFree =>
      'Avec l’offre gratuite, Google peut utiliser ces contenus et des personnes peuvent les relire.';

  @override
  String get aiNoticeRest =>
      'Votre historique complet n’est jamais envoyé. Sans l’IA, tout le reste fonctionne.';

  @override
  String get aiAgree => 'Accepter et activer l’IA';

  @override
  String get aiRefuse => 'Continuer sans l’IA';

  @override
  String get aiSetting => 'Fonctions IA';

  @override
  String get aiOff =>
      'L’IA est désactivée. Tout le reste fonctionne sans elle.';

  @override
  String get aiTurnOn => 'Activer l’IA';

  @override
  String get aiOffline =>
      'Pas de connexion à Internet. Réessayez une fois en ligne.';

  @override
  String get aiQuota =>
      'Les demandes gratuites sont épuisées pour le moment. Réessayez plus tard.';

  @override
  String get aiUnusable =>
      'L’IA n’a pas donné de réponse utilisable. Réessayez.';

  @override
  String get aiUnavailable =>
      'L’IA ne répond pas pour le moment. Réessayez plus tard.';

  @override
  String get listIntro =>
      'Écrivez vos dépenses et vos revenus d’un seul trait. L’IA prépare les écritures, et vous les vérifiez avant de les enregistrer.';

  @override
  String get listLabel => 'Votre liste';

  @override
  String get listExample => 'Déjeuner 2500, taxi 1500, Wave';

  @override
  String get listSend => 'Préparer les écritures';

  @override
  String get listSending => 'Lecture en cours…';

  @override
  String get listNothing =>
      'Aucune écriture trouvée. Dites ce que c’était et le montant, par exemple « Déjeuner 2500 ».';

  @override
  String get reviewTitle => 'Vérifier la liste';

  @override
  String get reviewText => 'Votre texte';

  @override
  String get reviewIntro =>
      'Propositions de l’IA. Décochez ce que vous ne voulez pas garder.';

  @override
  String get draftUnnamed => 'Sans nom';

  @override
  String get draftType => 'Type d’écriture';

  @override
  String draftKeep(String name) {
    return 'Garder $name';
  }

  @override
  String draftEdit(String name) {
    return 'Modifier $name';
  }

  @override
  String draftCategoryOf(String name) {
    return 'Catégorie pour $name';
  }

  @override
  String draftAccountOf(String name) {
    return 'Compte pour $name';
  }

  @override
  String get draftDoubt => 'Catégorie incertaine, à vous de choisir.';

  @override
  String get draftKind =>
      'Dépense ou revenu ? Un transfert s’ajoute avec le bouton +.';

  @override
  String get draftAmount => 'Indiquez le montant en FCFA.';

  @override
  String get draftDay => 'Choisissez la date.';

  @override
  String get draftAccount => 'Choisissez le compte.';

  @override
  String draftTooEarly(String account, String day) {
    return '$account est suivi depuis le $day. Changez la date ou le compte.';
  }

  @override
  String get draftsIncomplete =>
      'Complétez ou décochez les écritures signalées.';

  @override
  String get draftsNone => 'Aucune écriture gardée';

  @override
  String draftsSave(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Enregistrer $count écritures',
      one: 'Enregistrer 1 écriture',
    );
    return '$_temp0';
  }

  @override
  String draftsSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count écritures enregistrées',
      one: 'Écriture enregistrée',
    );
    return '$_temp0';
  }

  @override
  String get receipt => 'Reçu';

  @override
  String get quickList => 'Liste rapide';

  @override
  String get receiptPhoto => 'Photo du reçu';

  @override
  String get receiptHelp =>
      'L’IA prépare la dépense, et vous la vérifiez avant de l’enregistrer.';

  @override
  String get takePhoto => 'Prendre une photo';

  @override
  String get choosePhoto => 'Choisir une photo';

  @override
  String get photoFailed => 'La photo n’a pas pu être récupérée. Réessayez.';

  @override
  String get photoUnreadable =>
      'Cette image ne peut pas être ouverte. Choisissez-en une autre.';

  @override
  String get cropTitle => 'Recadrer';

  @override
  String get cropHint =>
      'Glissez les coins pour ne garder que le reçu. Le reste n’est ni envoyé ni enregistré.';

  @override
  String get cropDone => 'Utiliser cette photo';

  @override
  String get receiptTitle => 'Vérifier le reçu';

  @override
  String get receiptReading => 'Lecture du reçu en cours…';

  @override
  String get receiptByHand => 'Remplir à la main';

  @override
  String get receiptKept =>
      'Le reçu est gardé, et l’IA le lira plus tard. Vous pouvez déjà saisir le montant.';

  @override
  String get receiptOffline => 'Pas de connexion à Internet.';

  @override
  String receiptTyped(String amount) {
    return 'Vous aviez saisi $amount.';
  }

  @override
  String get receiptKeepMine => 'Garder ma saisie';

  @override
  String get receiptGone => 'Ce reçu n’existe plus.';

  @override
  String get eraseReceipt => 'Supprimer ce reçu';

  @override
  String get eraseReceiptTitle => 'Supprimer ce reçu ?';

  @override
  String get eraseReceiptBody =>
      'La photo est effacée pour de bon, et aucune dépense n’est enregistrée.';

  @override
  String openReceipts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count reçus à traiter',
      one: '1 reçu à traiter',
    );
    return '$_temp0';
  }

  @override
  String get openReceiptsTitle => 'Reçus à traiter';

  @override
  String get openReceiptsHelp =>
      'Les reçus en attente sont lus quand Calpay est ouvert et en ligne. Touchez un reçu pour le vérifier ou le remplir.';

  @override
  String get noOpenReceipts => 'Aucun reçu à traiter.';

  @override
  String get receiptQueued => 'En attente de lecture';

  @override
  String get receiptBeingRead => 'Lecture en cours…';

  @override
  String get receiptReady => 'À vérifier';

  @override
  String get receiptFailed => 'Non lu';

  @override
  String receiptTaken(String day) {
    return 'Photo du $day';
  }

  @override
  String receiptTakenTyped(String day, String amount) {
    return 'Photo du $day, $amount déjà saisis';
  }

  @override
  String get receiptIntro =>
      'Proposition de l’IA. Aucune dépense n’est enregistrée sans vous.';

  @override
  String get receiptUnreadable =>
      'L’IA n’a pas pu lire ce reçu. Réessayez, ou remplissez les champs vous-même.';

  @override
  String get receiptNoTotal => 'Montant non lu avec certitude : indiquez-le.';

  @override
  String get receiptNoDay => 'Date non lue avec certitude : choisissez-la.';

  @override
  String get receiptNoSplit =>
      'Les articles lus ne correspondent pas au total : la dépense n’est pas répartie.';

  @override
  String get saveExpense => 'Enregistrer la dépense';

  @override
  String get erasePhoto => 'Supprimer la photo';

  @override
  String get erasePhotoTitle => 'Supprimer la photo du reçu ?';

  @override
  String get erasePhotoBody =>
      'La dépense reste. La photo est effacée pour de bon, mais vos anciennes sauvegardes la contiennent encore.';

  @override
  String appVersion(String number) {
    return 'Version $number';
  }

  @override
  String get chatIntro =>
      'Posez une question sur votre argent : l’IA choisit les chiffres utiles, et Calpay les calcule et les affiche sous la réponse. Vous pouvez aussi écrire vos dépenses, par exemple « Café 1000, parking 500 ».';

  @override
  String get chatSent =>
      'Google reçoit votre message, ces totaux et les noms de vos catégories, comptes et objectifs, jamais vos écritures enregistrées. La discussion disparaît au verrouillage.';

  @override
  String get chatSide => 'Que voulez-vous faire ?';

  @override
  String get chatQuestion => 'Question';

  @override
  String get chatExampleSpent => 'Combien ai-je dépensé ce mois-ci ?';

  @override
  String get chatExampleBudgets => 'Que reste-t-il sur mes budgets ?';

  @override
  String get chatExampleGoals => 'Où en sont mes objectifs ?';

  @override
  String get chatField => 'Question ou liste de dépenses';

  @override
  String get chatSend => 'Envoyer';

  @override
  String get chatSending => 'Calpay cherche…';

  @override
  String get chatUnusable =>
      'L’IA n’a pas donné de réponse utilisable. Posez la question autrement.';

  @override
  String chatByCalpay(String what) {
    return '$what, calculé par Calpay';
  }

  @override
  String get chatToday => 'Aujourd’hui';

  @override
  String get chatNet => 'Solde net';

  @override
  String chatLeft(String name) {
    return 'Reste, $name';
  }

  @override
  String get chatNoBudget => 'Aucun budget';

  @override
  String get chatNoGoal => 'Aucun objectif';

  @override
  String get chatNoAdvice =>
      'Je ne donne pas de conseil en placement. Je peux vous montrer vos propres chiffres.';

  @override
  String get chatNoChange =>
      'Cela ne se fait pas dans la discussion. Corrigez une écriture en l’ouvrant, et passez par le bouton +, Comptes ou Prévoir pour le reste. Ici, je réponds à vos questions et je prépare vos dépenses et revenus, par exemple « Café 1000 ».';

  @override
  String chatPrepared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'J’ai préparé $count écritures.',
      one: 'J’ai préparé 1 écriture.',
    );
    return '$_temp0 Rien n’est encore enregistré.';
  }

  @override
  String chatPreparedTotal(int count, String total) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'J’ai préparé $count écritures',
      one: 'J’ai préparé 1 écriture',
    );
    return '$_temp0, pour $total. Rien n’est encore enregistré.';
  }

  @override
  String chatReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Vérifier les $count écritures',
      one: 'Vérifier l’écriture',
    );
    return '$_temp0';
  }

  @override
  String get chatSaved => 'C’est enregistré.';
}
