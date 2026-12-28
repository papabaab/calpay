import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('fr'),
    Locale('en'),
  ];

  /// No description provided for @navCashflow.
  ///
  /// In fr, this message translates to:
  /// **'Cashflow'**
  String get navCashflow;

  /// No description provided for @navAccounts.
  ///
  /// In fr, this message translates to:
  /// **'Comptes'**
  String get navAccounts;

  /// No description provided for @navPlan.
  ///
  /// In fr, this message translates to:
  /// **'Prévoir'**
  String get navPlan;

  /// No description provided for @navAssistant.
  ///
  /// In fr, this message translates to:
  /// **'Assistant'**
  String get navAssistant;

  /// No description provided for @addEntry.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une écriture'**
  String get addEntry;

  /// No description provided for @today.
  ///
  /// In fr, this message translates to:
  /// **'aujourd’hui'**
  String get today;

  /// No description provided for @amountCaption.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle dépense en FCFA, {day}'**
  String amountCaption(String day);

  /// No description provided for @paidWith.
  ///
  /// In fr, this message translates to:
  /// **'Payé avec'**
  String get paidWith;

  /// No description provided for @categoryOptional.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie, facultative'**
  String get categoryOptional;

  /// No description provided for @deleteLastDigit.
  ///
  /// In fr, this message translates to:
  /// **'Effacer le dernier chiffre'**
  String get deleteLastDigit;

  /// No description provided for @save.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get save;

  /// No description provided for @expenseSaved.
  ///
  /// In fr, this message translates to:
  /// **'Dépense enregistrée'**
  String get expenseSaved;

  /// No description provided for @saveFailed.
  ///
  /// In fr, this message translates to:
  /// **'La dépense n’a pas pu être enregistrée. Votre saisie est conservée, réessayez.'**
  String get saveFailed;

  /// No description provided for @back.
  ///
  /// In fr, this message translates to:
  /// **'Retour'**
  String get back;

  /// No description provided for @moneyIn.
  ///
  /// In fr, this message translates to:
  /// **'Entrées'**
  String get moneyIn;

  /// No description provided for @moneyOut.
  ///
  /// In fr, this message translates to:
  /// **'Sorties'**
  String get moneyOut;

  /// No description provided for @loadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Ces chiffres n’ont pas pu être lus.'**
  String get loadFailed;

  /// No description provided for @retry.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retry;

  /// No description provided for @keyLostTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vos données ne peuvent pas être ouvertes'**
  String get keyLostTitle;

  /// No description provided for @keyLostBody.
  ///
  /// In fr, this message translates to:
  /// **'Le téléphone ne donne plus accès à la clé qui protège vos données. Calpay n’a rien modifié ni effacé. Redémarrez le téléphone, puis réessayez. Si rien ne change, restaurez votre dernière sauvegarde.'**
  String get keyLostBody;

  /// No description provided for @openFailedTitle.
  ///
  /// In fr, this message translates to:
  /// **'Calpay n’a pas pu s’ouvrir'**
  String get openFailedTitle;

  /// No description provided for @openFailedBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos données n’ont pas été modifiées. Fermez l’app, puis réessayez.'**
  String get openFailedBody;

  /// No description provided for @catToSort.
  ///
  /// In fr, this message translates to:
  /// **'À classer'**
  String get catToSort;

  /// No description provided for @catFood.
  ///
  /// In fr, this message translates to:
  /// **'Alimentation'**
  String get catFood;

  /// No description provided for @catTransport.
  ///
  /// In fr, this message translates to:
  /// **'Transport'**
  String get catTransport;

  /// No description provided for @catHousing.
  ///
  /// In fr, this message translates to:
  /// **'Logement'**
  String get catHousing;

  /// No description provided for @catFamily.
  ///
  /// In fr, this message translates to:
  /// **'Famille'**
  String get catFamily;

  /// No description provided for @catBills.
  ///
  /// In fr, this message translates to:
  /// **'Factures'**
  String get catBills;

  /// No description provided for @catLeisure.
  ///
  /// In fr, this message translates to:
  /// **'Loisirs'**
  String get catLeisure;

  /// No description provided for @catHealth.
  ///
  /// In fr, this message translates to:
  /// **'Santé'**
  String get catHealth;

  /// No description provided for @catHome.
  ///
  /// In fr, this message translates to:
  /// **'Maison'**
  String get catHome;

  /// No description provided for @catFees.
  ///
  /// In fr, this message translates to:
  /// **'Frais'**
  String get catFees;

  /// No description provided for @catSalary.
  ///
  /// In fr, this message translates to:
  /// **'Salaire'**
  String get catSalary;

  /// No description provided for @catRefunds.
  ///
  /// In fr, this message translates to:
  /// **'Remboursements'**
  String get catRefunds;

  /// No description provided for @catOtherIncome.
  ///
  /// In fr, this message translates to:
  /// **'Autres revenus'**
  String get catOtherIncome;

  /// No description provided for @unlock.
  ///
  /// In fr, this message translates to:
  /// **'Déverrouiller'**
  String get unlock;

  /// No description provided for @unlockTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir Calpay'**
  String get unlockTitle;

  /// No description provided for @unlockReason.
  ///
  /// In fr, this message translates to:
  /// **'Pour voir vos comptes et vos chiffres'**
  String get unlockReason;

  /// No description provided for @noScreenLockTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ce téléphone n’est pas protégé'**
  String get noScreenLockTitle;

  /// No description provided for @noScreenLockBody.
  ///
  /// In fr, this message translates to:
  /// **'Il n’a ni code, ni empreinte, ni visage enregistré. Toute personne qui le prend en main peut voir vos comptes. Ajoutez un verrouillage d’écran dans les réglages du téléphone.'**
  String get noScreenLockBody;

  /// No description provided for @openAnyway.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir quand même'**
  String get openAnyway;

  /// No description provided for @savedAs.
  ///
  /// In fr, this message translates to:
  /// **'{amount}, {category}'**
  String savedAs(String amount, String category);

  /// No description provided for @edit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier'**
  String get edit;

  /// No description provided for @delete.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancel;

  /// No description provided for @add.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get add;

  /// No description provided for @archive.
  ///
  /// In fr, this message translates to:
  /// **'Archiver'**
  String get archive;

  /// No description provided for @unarchive.
  ///
  /// In fr, this message translates to:
  /// **'Réactiver'**
  String get unarchive;

  /// No description provided for @archivedSection.
  ///
  /// In fr, this message translates to:
  /// **'Archivés'**
  String get archivedSection;

  /// No description provided for @settings.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get settings;

  /// No description provided for @categories.
  ///
  /// In fr, this message translates to:
  /// **'Catégories'**
  String get categories;

  /// No description provided for @saveProblem.
  ///
  /// In fr, this message translates to:
  /// **'L’enregistrement a échoué. Votre saisie est conservée, réessayez.'**
  String get saveProblem;

  /// No description provided for @available.
  ///
  /// In fr, this message translates to:
  /// **'Disponible'**
  String get available;

  /// No description provided for @accountsTotal.
  ///
  /// In fr, this message translates to:
  /// **'Total des comptes'**
  String get accountsTotal;

  /// No description provided for @setAside.
  ///
  /// In fr, this message translates to:
  /// **'Réservé aux objectifs'**
  String get setAside;

  /// No description provided for @kindCash.
  ///
  /// In fr, this message translates to:
  /// **'Argent liquide'**
  String get kindCash;

  /// No description provided for @kindMobileMoney.
  ///
  /// In fr, this message translates to:
  /// **'Mobile money'**
  String get kindMobileMoney;

  /// No description provided for @kindBank.
  ///
  /// In fr, this message translates to:
  /// **'Banque'**
  String get kindBank;

  /// No description provided for @kindCrypto.
  ///
  /// In fr, this message translates to:
  /// **'Crypto, valeur saisie à la main'**
  String get kindCrypto;

  /// No description provided for @noAccounts.
  ///
  /// In fr, this message translates to:
  /// **'Créez votre premier compte pour commencer.'**
  String get noAccounts;

  /// No description provided for @transferBetween.
  ///
  /// In fr, this message translates to:
  /// **'Virement entre comptes'**
  String get transferBetween;

  /// No description provided for @newAccount.
  ///
  /// In fr, this message translates to:
  /// **'Nouveau compte'**
  String get newAccount;

  /// No description provided for @editAccount.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le compte'**
  String get editAccount;

  /// No description provided for @name.
  ///
  /// In fr, this message translates to:
  /// **'Nom'**
  String get name;

  /// No description provided for @accountKind.
  ///
  /// In fr, this message translates to:
  /// **'Type de compte'**
  String get accountKind;

  /// No description provided for @openingDate.
  ///
  /// In fr, this message translates to:
  /// **'Date d’ouverture'**
  String get openingDate;

  /// No description provided for @openingBalance.
  ///
  /// In fr, this message translates to:
  /// **'Solde à cette date, en FCFA'**
  String get openingBalance;

  /// No description provided for @openingHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ce que contenait le compte ce jour-là, avant toute écriture dans Calpay.'**
  String get openingHelp;

  /// No description provided for @invalidName.
  ///
  /// In fr, this message translates to:
  /// **'Donnez un nom de 1 à 60 caractères.'**
  String get invalidName;

  /// No description provided for @invalidBalance.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez un montant entier, par exemple 25 000.'**
  String get invalidBalance;

  /// No description provided for @openingFuture.
  ///
  /// In fr, this message translates to:
  /// **'La date d’ouverture ne peut pas être dans le futur.'**
  String get openingFuture;

  /// No description provided for @openingAfterFirst.
  ///
  /// In fr, this message translates to:
  /// **'Une écriture existe déjà le {day}. Choisissez cette date ou une date plus ancienne.'**
  String openingAfterFirst(String day);

  /// No description provided for @updateValueOf.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour {name}'**
  String updateValueOf(String name);

  /// No description provided for @currentValue.
  ///
  /// In fr, this message translates to:
  /// **'Valeur actuelle, en FCFA'**
  String get currentValue;

  /// No description provided for @valueHelp.
  ///
  /// In fr, this message translates to:
  /// **'Cette mise à jour change le solde, pas votre cashflow.'**
  String get valueHelp;

  /// No description provided for @update.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour'**
  String get update;

  /// No description provided for @addTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get addTitle;

  /// No description provided for @editTitle.
  ///
  /// In fr, this message translates to:
  /// **'Modifier l’écriture'**
  String get editTitle;

  /// No description provided for @expense.
  ///
  /// In fr, this message translates to:
  /// **'Dépense'**
  String get expense;

  /// No description provided for @income.
  ///
  /// In fr, this message translates to:
  /// **'Revenu'**
  String get income;

  /// No description provided for @transfer.
  ///
  /// In fr, this message translates to:
  /// **'Virement'**
  String get transfer;

  /// No description provided for @amount.
  ///
  /// In fr, this message translates to:
  /// **'Montant'**
  String get amount;

  /// No description provided for @currency.
  ///
  /// In fr, this message translates to:
  /// **'Devise'**
  String get currency;

  /// No description provided for @rateOf.
  ///
  /// In fr, this message translates to:
  /// **'1 {currency} en FCFA'**
  String rateOf(String currency);

  /// No description provided for @savedInFcfa.
  ///
  /// In fr, this message translates to:
  /// **'Enregistré en FCFA'**
  String get savedInFcfa;

  /// No description provided for @account.
  ///
  /// In fr, this message translates to:
  /// **'Compte'**
  String get account;

  /// No description provided for @category.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie'**
  String get category;

  /// No description provided for @fromAccount.
  ///
  /// In fr, this message translates to:
  /// **'De'**
  String get fromAccount;

  /// No description provided for @toAccount.
  ///
  /// In fr, this message translates to:
  /// **'Vers'**
  String get toAccount;

  /// No description provided for @feeLabel.
  ///
  /// In fr, this message translates to:
  /// **'Frais, comptés comme une dépense'**
  String get feeLabel;

  /// No description provided for @date.
  ///
  /// In fr, this message translates to:
  /// **'Date'**
  String get date;

  /// No description provided for @merchant.
  ///
  /// In fr, this message translates to:
  /// **'Commerce, facultatif'**
  String get merchant;

  /// No description provided for @purchaseNote.
  ///
  /// In fr, this message translates to:
  /// **'Type d’achat, facultatif'**
  String get purchaseNote;

  /// No description provided for @note.
  ///
  /// In fr, this message translates to:
  /// **'Note, facultative'**
  String get note;

  /// No description provided for @splitExpense.
  ///
  /// In fr, this message translates to:
  /// **'Répartir sur plusieurs catégories'**
  String get splitExpense;

  /// No description provided for @noSplit.
  ///
  /// In fr, this message translates to:
  /// **'Une seule catégorie'**
  String get noSplit;

  /// No description provided for @splitTitle.
  ///
  /// In fr, this message translates to:
  /// **'Répartition'**
  String get splitTitle;

  /// No description provided for @addPart.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une part'**
  String get addPart;

  /// No description provided for @removePart.
  ///
  /// In fr, this message translates to:
  /// **'Retirer cette part'**
  String get removePart;

  /// No description provided for @partCategory.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie de la part {n}'**
  String partCategory(int n);

  /// No description provided for @partAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant de la part {n}'**
  String partAmount(int n);

  /// No description provided for @splitLeft.
  ///
  /// In fr, this message translates to:
  /// **'Il reste {amount} à répartir.'**
  String splitLeft(String amount);

  /// No description provided for @splitOver.
  ///
  /// In fr, this message translates to:
  /// **'La répartition dépasse le total de {amount}.'**
  String splitOver(String amount);

  /// No description provided for @splitOk.
  ///
  /// In fr, this message translates to:
  /// **'La répartition correspond au total.'**
  String get splitOk;

  /// No description provided for @splitEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Chaque part doit avoir un montant.'**
  String get splitEmpty;

  /// No description provided for @sameAccount.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez deux comptes différents.'**
  String get sameAccount;

  /// No description provided for @entrySaved.
  ///
  /// In fr, this message translates to:
  /// **'Écriture enregistrée'**
  String get entrySaved;

  /// No description provided for @entryDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Écriture supprimée'**
  String get entryDeleted;

  /// No description provided for @cannotUndo.
  ///
  /// In fr, this message translates to:
  /// **'Cette écriture n’a pas pu être rétablie.'**
  String get cannotUndo;

  /// No description provided for @entryGone.
  ///
  /// In fr, this message translates to:
  /// **'Cette écriture n’existe plus.'**
  String get entryGone;

  /// No description provided for @futureDate.
  ///
  /// In fr, this message translates to:
  /// **'La date ne peut pas être dans le futur.'**
  String get futureDate;

  /// No description provided for @openingTitle.
  ///
  /// In fr, this message translates to:
  /// **'{account} commence le {day}'**
  String openingTitle(String account, String day);

  /// No description provided for @openingBody.
  ///
  /// In fr, this message translates to:
  /// **'Son solde d’ouverture compte déjà tout ce qui s’est passé avant cette date. Pour enregistrer l’écriture, faites commencer le compte le {day}.'**
  String openingBody(String day);

  /// No description provided for @openingKeeps.
  ///
  /// In fr, this message translates to:
  /// **'Avec le montant proposé, le solde d’aujourd’hui ne change pas.'**
  String get openingKeeps;

  /// No description provided for @changeOpening.
  ///
  /// In fr, this message translates to:
  /// **'Changer l’ouverture'**
  String get changeOpening;

  /// No description provided for @entries.
  ///
  /// In fr, this message translates to:
  /// **'Écritures'**
  String get entries;

  /// No description provided for @allEntries.
  ///
  /// In fr, this message translates to:
  /// **'Voir toutes les écritures'**
  String get allEntries;

  /// No description provided for @all.
  ///
  /// In fr, this message translates to:
  /// **'Toutes'**
  String get all;

  /// No description provided for @filterByCategory.
  ///
  /// In fr, this message translates to:
  /// **'Filtrer par catégorie'**
  String get filterByCategory;

  /// No description provided for @spentIn.
  ///
  /// In fr, this message translates to:
  /// **'{amount} de sorties'**
  String spentIn(String amount);

  /// No description provided for @receivedIn.
  ///
  /// In fr, this message translates to:
  /// **'{amount} d’entrées'**
  String receivedIn(String amount);

  /// No description provided for @noEntries.
  ///
  /// In fr, this message translates to:
  /// **'Aucune écriture ici.'**
  String get noEntries;

  /// No description provided for @valueUpdate.
  ///
  /// In fr, this message translates to:
  /// **'Mise à jour de valeur'**
  String get valueUpdate;

  /// No description provided for @transferFee.
  ///
  /// In fr, this message translates to:
  /// **'Frais de virement'**
  String get transferFee;

  /// No description provided for @fromTo.
  ///
  /// In fr, this message translates to:
  /// **'De {from} vers {to}'**
  String fromTo(String from, String to);

  /// No description provided for @editTransfer.
  ///
  /// In fr, this message translates to:
  /// **'Modifier le virement'**
  String get editTransfer;

  /// No description provided for @day.
  ///
  /// In fr, this message translates to:
  /// **'Jour'**
  String get day;

  /// No description provided for @week.
  ///
  /// In fr, this message translates to:
  /// **'Semaine'**
  String get week;

  /// No description provided for @month.
  ///
  /// In fr, this message translates to:
  /// **'Mois'**
  String get month;

  /// No description provided for @year.
  ///
  /// In fr, this message translates to:
  /// **'Année'**
  String get year;

  /// No description provided for @period.
  ///
  /// In fr, this message translates to:
  /// **'Période'**
  String get period;

  /// No description provided for @previousPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Période précédente'**
  String get previousPeriod;

  /// No description provided for @nextPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Période suivante'**
  String get nextPeriod;

  /// No description provided for @whereMoneyWent.
  ///
  /// In fr, this message translates to:
  /// **'Où est passé l’argent'**
  String get whereMoneyWent;

  /// No description provided for @nothingInPeriod.
  ///
  /// In fr, this message translates to:
  /// **'Aucune écriture sur cette période.'**
  String get nothingInPeriod;

  /// No description provided for @barLabel.
  ///
  /// In fr, this message translates to:
  /// **'{period} : entrées {moneyIn}, sorties {moneyOut}'**
  String barLabel(String period, String moneyIn, String moneyOut);

  /// No description provided for @expenseCategories.
  ///
  /// In fr, this message translates to:
  /// **'Dépenses'**
  String get expenseCategories;

  /// No description provided for @incomeCategories.
  ///
  /// In fr, this message translates to:
  /// **'Revenus'**
  String get incomeCategories;

  /// No description provided for @newCategory.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle catégorie'**
  String get newCategory;

  /// No description provided for @editCategory.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la catégorie'**
  String get editCategory;

  /// No description provided for @categoryRequired.
  ///
  /// In fr, this message translates to:
  /// **'Calpay s’en sert toujours : elle peut changer de nom, pas être archivée.'**
  String get categoryRequired;

  /// No description provided for @periodNet.
  ///
  /// In fr, this message translates to:
  /// **'{period}, solde net'**
  String periodNet(String period);

  /// No description provided for @pickDay.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une date'**
  String get pickDay;

  /// No description provided for @welcomeBody.
  ///
  /// In fr, this message translates to:
  /// **'Notez vos dépenses en quelques secondes et voyez où passe votre argent.'**
  String get welcomeBody;

  /// No description provided for @welcomePrivacy.
  ///
  /// In fr, this message translates to:
  /// **'Vos données restent sur ce téléphone. Internet est nécessaire pour vous connecter, plus ensuite.'**
  String get welcomePrivacy;

  /// No description provided for @continueWithGoogle.
  ///
  /// In fr, this message translates to:
  /// **'Continuer avec Google'**
  String get continueWithGoogle;

  /// No description provided for @signingIn.
  ///
  /// In fr, this message translates to:
  /// **'Connexion en cours…'**
  String get signingIn;

  /// No description provided for @signInOffline.
  ///
  /// In fr, this message translates to:
  /// **'Pas d’accès à Internet. La connexion en a besoin : activez le Wi-Fi ou les données mobiles, puis réessayez.'**
  String get signInOffline;

  /// No description provided for @signInStopped.
  ///
  /// In fr, this message translates to:
  /// **'La connexion n’est pas terminée. Réessayez.'**
  String get signInStopped;

  /// No description provided for @signInFailed.
  ///
  /// In fr, this message translates to:
  /// **'La connexion a échoué. Réessayez dans un moment.'**
  String get signInFailed;

  /// No description provided for @firstAccountsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vos comptes aujourd’hui'**
  String get firstAccountsTitle;

  /// No description provided for @firstAccountsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez ce que vous avez maintenant. Laissez vide ce que vous n’utilisez pas.'**
  String get firstAccountsHelp;

  /// No description provided for @firstAccountsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Remplissez au moins un compte. Écrivez 0 s’il est vide.'**
  String get firstAccountsEmpty;

  /// No description provided for @total.
  ///
  /// In fr, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @cashAccount.
  ///
  /// In fr, this message translates to:
  /// **'Espèces'**
  String get cashAccount;

  /// No description provided for @cryptoAccount.
  ///
  /// In fr, this message translates to:
  /// **'Crypto'**
  String get cryptoAccount;

  /// No description provided for @next.
  ///
  /// In fr, this message translates to:
  /// **'Continuer'**
  String get next;

  /// No description provided for @backup.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde'**
  String get backup;

  /// No description provided for @backupToday.
  ///
  /// In fr, this message translates to:
  /// **'Dernière sauvegarde aujourd’hui.'**
  String get backupToday;

  /// No description provided for @backupYesterday.
  ///
  /// In fr, this message translates to:
  /// **'Dernière sauvegarde hier.'**
  String get backupYesterday;

  /// No description provided for @backupDaysAgo.
  ///
  /// In fr, this message translates to:
  /// **'Dernière sauvegarde il y a {days} jours.'**
  String backupDaysAgo(int days);

  /// No description provided for @backupNever.
  ///
  /// In fr, this message translates to:
  /// **'Aucune sauvegarde pour le moment.'**
  String get backupNever;

  /// No description provided for @backupWhy.
  ///
  /// In fr, this message translates to:
  /// **'Sans sauvegarde, perdre le téléphone, c’est perdre vos données.'**
  String get backupWhy;

  /// No description provided for @createBackup.
  ///
  /// In fr, this message translates to:
  /// **'Créer une sauvegarde'**
  String get createBackup;

  /// No description provided for @restoreFile.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer un fichier'**
  String get restoreFile;

  /// No description provided for @backupPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe du fichier, {count} caractères minimum'**
  String backupPassword(int count);

  /// No description provided for @backupPasswordAgain.
  ///
  /// In fr, this message translates to:
  /// **'Répétez le mot de passe'**
  String get backupPasswordAgain;

  /// No description provided for @passwordCannotBeRecovered.
  ///
  /// In fr, this message translates to:
  /// **'Un mot de passe oublié ne peut pas être récupéré.'**
  String get passwordCannotBeRecovered;

  /// No description provided for @passwordsDiffer.
  ///
  /// In fr, this message translates to:
  /// **'Les deux mots de passe sont différents.'**
  String get passwordsDiffer;

  /// No description provided for @keepPasswordSafe.
  ///
  /// In fr, this message translates to:
  /// **'Notez ce mot de passe en lieu sûr. Oublié, il ne peut pas être récupéré.'**
  String get keepPasswordSafe;

  /// No description provided for @chooseWhereToSave.
  ///
  /// In fr, this message translates to:
  /// **'Choisir où enregistrer'**
  String get chooseWhereToSave;

  /// No description provided for @backupPreparing.
  ///
  /// In fr, this message translates to:
  /// **'Préparation de la sauvegarde…'**
  String get backupPreparing;

  /// No description provided for @backupSaved.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde enregistrée.'**
  String get backupSaved;

  /// No description provided for @autoBackup.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde automatique sur Google Drive'**
  String get autoBackup;

  /// No description provided for @autoBackupOff.
  ///
  /// In fr, this message translates to:
  /// **'Jamais'**
  String get autoBackupOff;

  /// No description provided for @everyDay.
  ///
  /// In fr, this message translates to:
  /// **'Chaque jour'**
  String get everyDay;

  /// No description provided for @everyWeek.
  ///
  /// In fr, this message translates to:
  /// **'Chaque semaine'**
  String get everyWeek;

  /// No description provided for @everyMonth.
  ///
  /// In fr, this message translates to:
  /// **'Chaque mois'**
  String get everyMonth;

  /// No description provided for @autoBackupSending.
  ///
  /// In fr, this message translates to:
  /// **'Envoi vers Google Drive…'**
  String get autoBackupSending;

  /// No description provided for @autoBackupLast.
  ///
  /// In fr, this message translates to:
  /// **'Dernier envoi : {day}.'**
  String autoBackupLast(String day);

  /// No description provided for @autoBackupTurnOn.
  ///
  /// In fr, this message translates to:
  /// **'Activer et envoyer'**
  String get autoBackupTurnOn;

  /// No description provided for @autoBackupHow.
  ///
  /// In fr, this message translates to:
  /// **'Calpay envoie une sauvegarde dans votre Google Drive, quand vous ouvrez l’app et qu’il y a Internet. Google va vous demander votre accord : Calpay ne voit que ses propres fichiers. Les {count} dernières sont gardées, les plus anciennes vont à la corbeille.'**
  String autoBackupHow(int count);

  /// No description provided for @autoBackupPassword.
  ///
  /// In fr, this message translates to:
  /// **'Calpay garde ce mot de passe chiffré sur ce téléphone. Retenez-le aussi : sans lui, un autre téléphone ne pourra pas ouvrir vos sauvegardes.'**
  String get autoBackupPassword;

  /// No description provided for @autoBackupLate.
  ///
  /// In fr, this message translates to:
  /// **'La sauvegarde automatique ne passe plus. Dernier envoi : {day}.'**
  String autoBackupLate(String day);

  /// No description provided for @driveOffline.
  ///
  /// In fr, this message translates to:
  /// **'Pas d’accès à Internet. La sauvegarde n’est pas partie.'**
  String get driveOffline;

  /// No description provided for @driveNotAllowed.
  ///
  /// In fr, this message translates to:
  /// **'Google n’a pas donné accès à votre Drive. La sauvegarde n’est pas partie.'**
  String get driveNotAllowed;

  /// No description provided for @driveFull.
  ///
  /// In fr, this message translates to:
  /// **'Votre Google Drive est plein. La sauvegarde n’est pas partie.'**
  String get driveFull;

  /// No description provided for @driveFailed.
  ///
  /// In fr, this message translates to:
  /// **'La sauvegarde n’est pas partie. Réessayez plus tard.'**
  String get driveFailed;

  /// No description provided for @backupFailed.
  ///
  /// In fr, this message translates to:
  /// **'La sauvegarde a échoué. Vérifiez l’espace libre, ou choisissez un autre endroit.'**
  String get backupFailed;

  /// No description provided for @restoreInstead.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer une sauvegarde'**
  String get restoreInstead;

  /// No description provided for @restoreTitle.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer cette sauvegarde ?'**
  String get restoreTitle;

  /// No description provided for @restoreReplaces.
  ///
  /// In fr, this message translates to:
  /// **'Elle remplacera tout ce que contient Calpay sur ce téléphone.'**
  String get restoreReplaces;

  /// No description provided for @restoreReopens.
  ///
  /// In fr, this message translates to:
  /// **'Calpay se rouvrira ensuite, verrouillé.'**
  String get restoreReopens;

  /// No description provided for @showPassword.
  ///
  /// In fr, this message translates to:
  /// **'Afficher le mot de passe'**
  String get showPassword;

  /// No description provided for @hidePassword.
  ///
  /// In fr, this message translates to:
  /// **'Masquer le mot de passe'**
  String get hidePassword;

  /// No description provided for @showAmounts.
  ///
  /// In fr, this message translates to:
  /// **'Afficher les montants'**
  String get showAmounts;

  /// No description provided for @hideAmounts.
  ///
  /// In fr, this message translates to:
  /// **'Masquer les montants'**
  String get hideAmounts;

  /// No description provided for @amountHidden.
  ///
  /// In fr, this message translates to:
  /// **'Montant masqué'**
  String get amountHidden;

  /// No description provided for @categoryOrderHelp.
  ///
  /// In fr, this message translates to:
  /// **'Appuyez longuement sur une catégorie, puis glissez-la pour changer l’ordre.'**
  String get categoryOrderHelp;

  /// No description provided for @filePassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe du fichier'**
  String get filePassword;

  /// No description provided for @restore.
  ///
  /// In fr, this message translates to:
  /// **'Restaurer'**
  String get restore;

  /// No description provided for @restoring.
  ///
  /// In fr, this message translates to:
  /// **'Restauration en cours…'**
  String get restoring;

  /// No description provided for @restored.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarde restaurée.'**
  String get restored;

  /// No description provided for @restoreWrongPassword.
  ///
  /// In fr, this message translates to:
  /// **'Mot de passe incorrect, ou ce fichier n’est pas une sauvegarde de Calpay. Rien n’a changé sur ce téléphone.'**
  String get restoreWrongPassword;

  /// No description provided for @restoreDamaged.
  ///
  /// In fr, this message translates to:
  /// **'Ce fichier est abîmé et ne peut pas être restauré. Rien n’a changé sur ce téléphone.'**
  String get restoreDamaged;

  /// No description provided for @restoreNewer.
  ///
  /// In fr, this message translates to:
  /// **'Cette sauvegarde vient d’une version plus récente de Calpay. Mettez l’app à jour, puis réessayez.'**
  String get restoreNewer;

  /// No description provided for @restoreFailed.
  ///
  /// In fr, this message translates to:
  /// **'La restauration a échoué. Rien n’a changé sur ce téléphone.'**
  String get restoreFailed;

  /// No description provided for @restoreSignIn.
  ///
  /// In fr, this message translates to:
  /// **'Calpay se rouvrira ensuite et demandera votre compte Google.'**
  String get restoreSignIn;

  /// No description provided for @lockSetting.
  ///
  /// In fr, this message translates to:
  /// **'Verrouillage'**
  String get lockSetting;

  /// No description provided for @lockAtOnce.
  ///
  /// In fr, this message translates to:
  /// **'Immédiatement'**
  String get lockAtOnce;

  /// No description provided for @lockAfter.
  ///
  /// In fr, this message translates to:
  /// **'Après {minutes} min'**
  String lockAfter(int minutes);

  /// No description provided for @language.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get language;

  /// No description provided for @googleAccount.
  ///
  /// In fr, this message translates to:
  /// **'Compte Google'**
  String get googleAccount;

  /// No description provided for @googleConnected.
  ///
  /// In fr, this message translates to:
  /// **'Connecté'**
  String get googleConnected;

  /// No description provided for @signOutKeepData.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter, sans effacer les données'**
  String get signOutKeepData;

  /// No description provided for @signOutTitle.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter ?'**
  String get signOutTitle;

  /// No description provided for @signOutBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos données restent sur ce téléphone, mais Calpay reste fermé jusqu’à votre prochaine connexion, même pour noter une dépense. Cette connexion demandera Internet.'**
  String get signOutBody;

  /// No description provided for @signOutSameAccount.
  ///
  /// In fr, this message translates to:
  /// **'Vous devrez revenir avec le même compte : {email}'**
  String signOutSameAccount(String email);

  /// No description provided for @signOutOffline.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes hors ligne. Si vous vous déconnectez maintenant, vous ne pourrez pas rouvrir Calpay avant d’avoir retrouvé Internet.'**
  String get signOutOffline;

  /// No description provided for @signOut.
  ///
  /// In fr, this message translates to:
  /// **'Se déconnecter'**
  String get signOut;

  /// No description provided for @signingOut.
  ///
  /// In fr, this message translates to:
  /// **'Déconnexion…'**
  String get signingOut;

  /// No description provided for @staySignedIn.
  ///
  /// In fr, this message translates to:
  /// **'Rester connecté'**
  String get staySignedIn;

  /// No description provided for @signOutFailed.
  ///
  /// In fr, this message translates to:
  /// **'La déconnexion a échoué. Réessayez.'**
  String get signOutFailed;

  /// No description provided for @signedOutBody.
  ///
  /// In fr, this message translates to:
  /// **'Vous êtes déconnecté. Connectez-vous avec le même compte Google pour retrouver vos données.'**
  String get signedOutBody;

  /// No description provided for @otherAccount.
  ///
  /// In fr, this message translates to:
  /// **'Les données de ce téléphone appartiennent à un autre compte Google. Pour utiliser celui-ci, il faut d’abord les sauvegarder, puis les effacer.'**
  String get otherAccount;

  /// No description provided for @pickOtherAccount.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un autre compte'**
  String get pickOtherAccount;

  /// No description provided for @backUpThenErase.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegarder puis effacer'**
  String get backUpThenErase;

  /// No description provided for @changeAccount.
  ///
  /// In fr, this message translates to:
  /// **'Changer de compte'**
  String get changeAccount;

  /// No description provided for @changeAccountBody.
  ///
  /// In fr, this message translates to:
  /// **'Sauvegardez d’abord vos données, puis effacez-les de ce téléphone. Vous pourrez restaurer le fichier après vous être connecté avec le nouveau compte.'**
  String get changeAccountBody;

  /// No description provided for @eraseAll.
  ///
  /// In fr, this message translates to:
  /// **'Effacer toutes les données'**
  String get eraseAll;

  /// No description provided for @eraseTitle.
  ///
  /// In fr, this message translates to:
  /// **'Effacer toutes les données ?'**
  String get eraseTitle;

  /// No description provided for @eraseBody.
  ///
  /// In fr, this message translates to:
  /// **'Vos comptes, vos écritures et vos reçus seront effacés définitivement de ce téléphone. Les sauvegardes enregistrées ailleurs ne sont pas effacées.'**
  String get eraseBody;

  /// No description provided for @erase.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get erase;

  /// No description provided for @erasing.
  ///
  /// In fr, this message translates to:
  /// **'Effacement…'**
  String get erasing;

  /// No description provided for @keepData.
  ///
  /// In fr, this message translates to:
  /// **'Garder mes données'**
  String get keepData;

  /// No description provided for @eraseFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’effacement n’a pas pu se terminer. Réessayez.'**
  String get eraseFailed;

  /// No description provided for @budgetsOf.
  ///
  /// In fr, this message translates to:
  /// **'Budgets : {month}'**
  String budgetsOf(String month);

  /// No description provided for @noBudgets.
  ///
  /// In fr, this message translates to:
  /// **'Aucun budget pour l’instant. Touchez une catégorie pour fixer un montant par mois.'**
  String get noBudgets;

  /// No description provided for @withoutBudget.
  ///
  /// In fr, this message translates to:
  /// **'Sans budget'**
  String get withoutBudget;

  /// No description provided for @monthlyBudget.
  ///
  /// In fr, this message translates to:
  /// **'Budget par mois, en FCFA'**
  String get monthlyBudget;

  /// No description provided for @invalidBudget.
  ///
  /// In fr, this message translates to:
  /// **'Tapez un montant entier, par exemple 25 000.'**
  String get invalidBudget;

  /// No description provided for @averageSpent.
  ///
  /// In fr, this message translates to:
  /// **'Dépense moyenne par mois : {amount} (mois comptés : {months}).'**
  String averageSpent(String amount, int months);

  /// No description provided for @budgetFrom.
  ///
  /// In fr, this message translates to:
  /// **'Ce montant vaut dès ce mois-ci. Les mois passés ne changent pas.'**
  String get budgetFrom;

  /// No description provided for @removeBudget.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ce budget'**
  String get removeBudget;

  /// No description provided for @budgetLeft.
  ///
  /// In fr, this message translates to:
  /// **'Il reste {amount}.'**
  String budgetLeft(String amount);

  /// No description provided for @budgetSoon.
  ///
  /// In fr, this message translates to:
  /// **'Bientôt atteint.'**
  String get budgetSoon;

  /// No description provided for @budgetUsedUp.
  ///
  /// In fr, this message translates to:
  /// **'Budget atteint.'**
  String get budgetUsedUp;

  /// No description provided for @budgetOver.
  ///
  /// In fr, this message translates to:
  /// **'Dépassé de {amount}.'**
  String budgetOver(String amount);

  /// No description provided for @budgetReached.
  ///
  /// In fr, this message translates to:
  /// **'{category} : {percent} % du budget.'**
  String budgetReached(String category, int percent);

  /// No description provided for @budgetAlerts.
  ///
  /// In fr, this message translates to:
  /// **'Alertes de budget, à 80 % et 100 %'**
  String get budgetAlerts;

  /// No description provided for @upcoming.
  ///
  /// In fr, this message translates to:
  /// **'À venir'**
  String get upcoming;

  /// No description provided for @noRecurring.
  ///
  /// In fr, this message translates to:
  /// **'Loyer, abonnement, salaire : ajoutez ce qui revient, Calpay vous le proposera à la bonne date.'**
  String get noRecurring;

  /// No description provided for @addRecurring.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter une saisie récurrente'**
  String get addRecurring;

  /// No description provided for @newRecurring.
  ///
  /// In fr, this message translates to:
  /// **'Saisie récurrente'**
  String get newRecurring;

  /// No description provided for @editRecurring.
  ///
  /// In fr, this message translates to:
  /// **'Modifier la saisie récurrente'**
  String get editRecurring;

  /// No description provided for @recurringExample.
  ///
  /// In fr, this message translates to:
  /// **'Loyer, par exemple'**
  String get recurringExample;

  /// No description provided for @amountFcfa.
  ///
  /// In fr, this message translates to:
  /// **'Montant, en FCFA'**
  String get amountFcfa;

  /// No description provided for @comesBack.
  ///
  /// In fr, this message translates to:
  /// **'Revient chaque'**
  String get comesBack;

  /// No description provided for @nextDate.
  ///
  /// In fr, this message translates to:
  /// **'Prochaine date'**
  String get nextDate;

  /// No description provided for @recurringHelp.
  ///
  /// In fr, this message translates to:
  /// **'Rien n’est enregistré sans votre accord. Le 29, le 30 ou le 31 devient le dernier jour des mois plus courts.'**
  String get recurringHelp;

  /// No description provided for @deleteRecurring.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cette saisie récurrente'**
  String get deleteRecurring;

  /// No description provided for @deleteRecurringHelp.
  ///
  /// In fr, this message translates to:
  /// **'Ce qui attend votre réponse disparaît aussi. Les écritures déjà confirmées restent.'**
  String get deleteRecurringHelp;

  /// No description provided for @ruleSaved.
  ///
  /// In fr, this message translates to:
  /// **'Saisie récurrente enregistrée'**
  String get ruleSaved;

  /// No description provided for @ruleDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Saisie récurrente supprimée'**
  String get ruleDeleted;

  /// No description provided for @ruleGone.
  ///
  /// In fr, this message translates to:
  /// **'Cette saisie récurrente n’existe plus.'**
  String get ruleGone;

  /// No description provided for @confirm.
  ///
  /// In fr, this message translates to:
  /// **'Confirmer'**
  String get confirm;

  /// No description provided for @skip.
  ///
  /// In fr, this message translates to:
  /// **'Ignorer'**
  String get skip;

  /// No description provided for @otherAmount.
  ///
  /// In fr, this message translates to:
  /// **'Autre montant ou autre date'**
  String get otherAmount;

  /// No description provided for @onlyThisTime.
  ///
  /// In fr, this message translates to:
  /// **'Seulement pour cette fois.'**
  String get onlyThisTime;

  /// No description provided for @dueSince.
  ///
  /// In fr, this message translates to:
  /// **'{days, plural, =0{Prévu aujourd’hui} =1{Prévu hier} other{Prévu le {day}}}, avec {account}'**
  String dueSince(int days, String day, String account);

  /// No description provided for @dueIn.
  ///
  /// In fr, this message translates to:
  /// **'{days, plural, =1{demain} other{dans {days} jours}}'**
  String dueIn(int days);

  /// No description provided for @dueConfirmed.
  ///
  /// In fr, this message translates to:
  /// **'{label} : {amount} enregistrés'**
  String dueConfirmed(String label, String amount);

  /// No description provided for @dueSkipped.
  ///
  /// In fr, this message translates to:
  /// **'{label} : ignoré cette fois'**
  String dueSkipped(String label);

  /// No description provided for @answerFailed.
  ///
  /// In fr, this message translates to:
  /// **'Rien n’a été enregistré. Réessayez, ou choisissez une autre date.'**
  String get answerFailed;

  /// No description provided for @undoFailed.
  ///
  /// In fr, this message translates to:
  /// **'L’annulation a échoué. Réessayez.'**
  String get undoFailed;

  /// No description provided for @reminders.
  ///
  /// In fr, this message translates to:
  /// **'Rappels'**
  String get reminders;

  /// No description provided for @dueOnDay.
  ///
  /// In fr, this message translates to:
  /// **'Prévu {day}'**
  String dueOnDay(String day);

  /// No description provided for @reminderHelp.
  ///
  /// In fr, this message translates to:
  /// **'Un rappel arrive la veille, vers 9 h. Il montre le nom, jamais le montant.'**
  String get reminderHelp;

  /// No description provided for @remindersOff.
  ///
  /// In fr, this message translates to:
  /// **'Pas de rappel : les notifications de Calpay sont bloquées dans les réglages d’Android.'**
  String get remindersOff;

  /// No description provided for @goals.
  ///
  /// In fr, this message translates to:
  /// **'Objectifs d’épargne'**
  String get goals;

  /// No description provided for @noGoals.
  ///
  /// In fr, this message translates to:
  /// **'Un ordinateur, une fête, un voyage : fixez un montant et une date, Calpay calcule combien réserver chaque mois.'**
  String get noGoals;

  /// No description provided for @addGoal.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un objectif'**
  String get addGoal;

  /// No description provided for @newGoal.
  ///
  /// In fr, this message translates to:
  /// **'Objectif d’épargne'**
  String get newGoal;

  /// No description provided for @editGoal.
  ///
  /// In fr, this message translates to:
  /// **'Modifier l’objectif'**
  String get editGoal;

  /// No description provided for @goalExample.
  ///
  /// In fr, this message translates to:
  /// **'Ordinateur, par exemple'**
  String get goalExample;

  /// No description provided for @goalAmount.
  ///
  /// In fr, this message translates to:
  /// **'Montant à atteindre, en FCFA'**
  String get goalAmount;

  /// No description provided for @goalDate.
  ///
  /// In fr, this message translates to:
  /// **'Date visée'**
  String get goalDate;

  /// No description provided for @goalProgress.
  ///
  /// In fr, this message translates to:
  /// **'{saved} sur {target}'**
  String goalProgress(String saved, String target);

  /// No description provided for @goalMonthly.
  ///
  /// In fr, this message translates to:
  /// **'{amount} par mois jusqu’en {month}'**
  String goalMonthly(String amount, String month);

  /// No description provided for @goalLastMonth.
  ///
  /// In fr, this message translates to:
  /// **'{amount} à réserver ce mois-ci'**
  String goalLastMonth(String amount);

  /// No description provided for @goalLate.
  ///
  /// In fr, this message translates to:
  /// **'Date passée, il manque {amount}'**
  String goalLate(String amount);

  /// No description provided for @goalReached.
  ///
  /// In fr, this message translates to:
  /// **'Objectif atteint'**
  String get goalReached;

  /// No description provided for @setAsideAction.
  ///
  /// In fr, this message translates to:
  /// **'Réserver'**
  String get setAsideAction;

  /// No description provided for @takeBack.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get takeBack;

  /// No description provided for @setAsideHelp.
  ///
  /// In fr, this message translates to:
  /// **'L’argent reste sur son compte, mais ne compte plus dans « Disponible ». Après l’achat, reprenez-le ou supprimez l’objectif.'**
  String get setAsideHelp;

  /// No description provided for @goalMoved.
  ///
  /// In fr, this message translates to:
  /// **'{goal} : {amount} réservés'**
  String goalMoved(String goal, String amount);

  /// No description provided for @goalTaken.
  ///
  /// In fr, this message translates to:
  /// **'{goal} : {amount} repris'**
  String goalTaken(String goal, String amount);

  /// No description provided for @takeTooMuch.
  ///
  /// In fr, this message translates to:
  /// **'Vous n’avez réservé que {amount}.'**
  String takeTooMuch(String amount);

  /// No description provided for @deleteGoal.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer cet objectif'**
  String get deleteGoal;

  /// No description provided for @deleteGoalHelp.
  ///
  /// In fr, this message translates to:
  /// **'L’argent réservé redevient disponible. Aucun compte ne change.'**
  String get deleteGoalHelp;

  /// No description provided for @goalStored.
  ///
  /// In fr, this message translates to:
  /// **'Objectif enregistré'**
  String get goalStored;

  /// No description provided for @goalDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Objectif supprimé'**
  String get goalDeleted;

  /// No description provided for @goalGone.
  ///
  /// In fr, this message translates to:
  /// **'Cet objectif n’existe plus.'**
  String get goalGone;

  /// No description provided for @aiNoticeTitle.
  ///
  /// In fr, this message translates to:
  /// **'Avant d’utiliser l’IA'**
  String get aiNoticeTitle;

  /// No description provided for @aiNoticeIntro.
  ///
  /// In fr, this message translates to:
  /// **'L’IA lit vos reçus, transforme vos listes en écritures et répond à vos questions. Pour cela, Calpay envoie à Google :'**
  String get aiNoticeIntro;

  /// No description provided for @aiSendsText.
  ///
  /// In fr, this message translates to:
  /// **'la photo du reçu ou le texte que vous tapez'**
  String get aiSendsText;

  /// No description provided for @aiSendsNames.
  ///
  /// In fr, this message translates to:
  /// **'le nom de vos catégories, de vos comptes et de vos objectifs'**
  String get aiSendsNames;

  /// No description provided for @aiSendsTotals.
  ///
  /// In fr, this message translates to:
  /// **'les totaux utiles à votre question'**
  String get aiSendsTotals;

  /// No description provided for @aiNoticeFree.
  ///
  /// In fr, this message translates to:
  /// **'Avec l’offre gratuite, Google peut utiliser ces contenus et des personnes peuvent les relire.'**
  String get aiNoticeFree;

  /// No description provided for @aiNoticeRest.
  ///
  /// In fr, this message translates to:
  /// **'Votre historique complet n’est jamais envoyé. Sans l’IA, tout le reste fonctionne.'**
  String get aiNoticeRest;

  /// No description provided for @aiAgree.
  ///
  /// In fr, this message translates to:
  /// **'Accepter et activer l’IA'**
  String get aiAgree;

  /// No description provided for @aiRefuse.
  ///
  /// In fr, this message translates to:
  /// **'Continuer sans l’IA'**
  String get aiRefuse;

  /// No description provided for @aiSetting.
  ///
  /// In fr, this message translates to:
  /// **'Fonctions IA'**
  String get aiSetting;

  /// No description provided for @aiOff.
  ///
  /// In fr, this message translates to:
  /// **'L’IA est désactivée. Tout le reste fonctionne sans elle.'**
  String get aiOff;

  /// No description provided for @aiTurnOn.
  ///
  /// In fr, this message translates to:
  /// **'Activer l’IA'**
  String get aiTurnOn;

  /// No description provided for @aiOffline.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion à Internet. Réessayez une fois en ligne.'**
  String get aiOffline;

  /// No description provided for @aiQuota.
  ///
  /// In fr, this message translates to:
  /// **'Les demandes gratuites sont épuisées pour le moment. Réessayez plus tard.'**
  String get aiQuota;

  /// No description provided for @aiUnusable.
  ///
  /// In fr, this message translates to:
  /// **'L’IA n’a pas donné de réponse utilisable. Réessayez.'**
  String get aiUnusable;

  /// No description provided for @aiUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'L’IA ne répond pas pour le moment. Réessayez plus tard.'**
  String get aiUnavailable;

  /// No description provided for @listIntro.
  ///
  /// In fr, this message translates to:
  /// **'Écrivez vos dépenses et vos revenus d’un seul trait. L’IA prépare les écritures, et vous les vérifiez avant de les enregistrer.'**
  String get listIntro;

  /// No description provided for @listLabel.
  ///
  /// In fr, this message translates to:
  /// **'Votre liste'**
  String get listLabel;

  /// No description provided for @listExample.
  ///
  /// In fr, this message translates to:
  /// **'Déjeuner 2500, taxi 1500, Wave'**
  String get listExample;

  /// No description provided for @listSend.
  ///
  /// In fr, this message translates to:
  /// **'Préparer les écritures'**
  String get listSend;

  /// No description provided for @listSending.
  ///
  /// In fr, this message translates to:
  /// **'Lecture en cours…'**
  String get listSending;

  /// No description provided for @listNothing.
  ///
  /// In fr, this message translates to:
  /// **'Aucune écriture trouvée. Dites ce que c’était et le montant, par exemple « Déjeuner 2500 ».'**
  String get listNothing;

  /// No description provided for @reviewTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier la liste'**
  String get reviewTitle;

  /// No description provided for @reviewText.
  ///
  /// In fr, this message translates to:
  /// **'Votre texte'**
  String get reviewText;

  /// No description provided for @reviewIntro.
  ///
  /// In fr, this message translates to:
  /// **'Propositions de l’IA. Décochez ce que vous ne voulez pas garder.'**
  String get reviewIntro;

  /// No description provided for @draftUnnamed.
  ///
  /// In fr, this message translates to:
  /// **'Sans nom'**
  String get draftUnnamed;

  /// No description provided for @draftType.
  ///
  /// In fr, this message translates to:
  /// **'Type d’écriture'**
  String get draftType;

  /// No description provided for @draftKeep.
  ///
  /// In fr, this message translates to:
  /// **'Garder {name}'**
  String draftKeep(String name);

  /// No description provided for @draftEdit.
  ///
  /// In fr, this message translates to:
  /// **'Modifier {name}'**
  String draftEdit(String name);

  /// No description provided for @draftCategoryOf.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie pour {name}'**
  String draftCategoryOf(String name);

  /// No description provided for @draftAccountOf.
  ///
  /// In fr, this message translates to:
  /// **'Compte pour {name}'**
  String draftAccountOf(String name);

  /// No description provided for @draftDoubt.
  ///
  /// In fr, this message translates to:
  /// **'Catégorie incertaine, à vous de choisir.'**
  String get draftDoubt;

  /// No description provided for @draftKind.
  ///
  /// In fr, this message translates to:
  /// **'Dépense ou revenu ? Un transfert s’ajoute avec le bouton +.'**
  String get draftKind;

  /// No description provided for @draftAmount.
  ///
  /// In fr, this message translates to:
  /// **'Indiquez le montant en FCFA.'**
  String get draftAmount;

  /// No description provided for @draftDay.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez la date.'**
  String get draftDay;

  /// No description provided for @draftAccount.
  ///
  /// In fr, this message translates to:
  /// **'Choisissez le compte.'**
  String get draftAccount;

  /// No description provided for @draftTooEarly.
  ///
  /// In fr, this message translates to:
  /// **'{account} est suivi depuis le {day}. Changez la date ou le compte.'**
  String draftTooEarly(String account, String day);

  /// No description provided for @draftsIncomplete.
  ///
  /// In fr, this message translates to:
  /// **'Complétez ou décochez les écritures signalées.'**
  String get draftsIncomplete;

  /// No description provided for @draftsNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune écriture gardée'**
  String get draftsNone;

  /// No description provided for @draftsSave.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Enregistrer 1 écriture} other{Enregistrer {count} écritures}}'**
  String draftsSave(int count);

  /// No description provided for @draftsSaved.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Écriture enregistrée} other{{count} écritures enregistrées}}'**
  String draftsSaved(int count);

  /// No description provided for @receipt.
  ///
  /// In fr, this message translates to:
  /// **'Reçu'**
  String get receipt;

  /// No description provided for @quickList.
  ///
  /// In fr, this message translates to:
  /// **'Liste rapide'**
  String get quickList;

  /// No description provided for @receiptPhoto.
  ///
  /// In fr, this message translates to:
  /// **'Photo du reçu'**
  String get receiptPhoto;

  /// No description provided for @receiptHelp.
  ///
  /// In fr, this message translates to:
  /// **'L’IA prépare la dépense, et vous la vérifiez avant de l’enregistrer.'**
  String get receiptHelp;

  /// No description provided for @takePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Prendre une photo'**
  String get takePhoto;

  /// No description provided for @choosePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Choisir une photo'**
  String get choosePhoto;

  /// No description provided for @photoFailed.
  ///
  /// In fr, this message translates to:
  /// **'La photo n’a pas pu être récupérée. Réessayez.'**
  String get photoFailed;

  /// No description provided for @photoUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'Cette image ne peut pas être ouverte. Choisissez-en une autre.'**
  String get photoUnreadable;

  /// No description provided for @cropTitle.
  ///
  /// In fr, this message translates to:
  /// **'Recadrer'**
  String get cropTitle;

  /// No description provided for @cropHint.
  ///
  /// In fr, this message translates to:
  /// **'Glissez les coins pour ne garder que le reçu. Le reste n’est ni envoyé ni enregistré.'**
  String get cropHint;

  /// No description provided for @cropDone.
  ///
  /// In fr, this message translates to:
  /// **'Utiliser cette photo'**
  String get cropDone;

  /// No description provided for @receiptTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifier le reçu'**
  String get receiptTitle;

  /// No description provided for @receiptReading.
  ///
  /// In fr, this message translates to:
  /// **'Lecture du reçu en cours…'**
  String get receiptReading;

  /// No description provided for @receiptByHand.
  ///
  /// In fr, this message translates to:
  /// **'Remplir à la main'**
  String get receiptByHand;

  /// No description provided for @receiptKept.
  ///
  /// In fr, this message translates to:
  /// **'Le reçu est gardé, et l’IA le lira plus tard. Vous pouvez déjà saisir le montant.'**
  String get receiptKept;

  /// No description provided for @receiptOffline.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion à Internet.'**
  String get receiptOffline;

  /// No description provided for @receiptTyped.
  ///
  /// In fr, this message translates to:
  /// **'Vous aviez saisi {amount}.'**
  String receiptTyped(String amount);

  /// No description provided for @receiptKeepMine.
  ///
  /// In fr, this message translates to:
  /// **'Garder ma saisie'**
  String get receiptKeepMine;

  /// No description provided for @receiptGone.
  ///
  /// In fr, this message translates to:
  /// **'Ce reçu n’existe plus.'**
  String get receiptGone;

  /// No description provided for @eraseReceipt.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce reçu'**
  String get eraseReceipt;

  /// No description provided for @eraseReceiptTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer ce reçu ?'**
  String get eraseReceiptTitle;

  /// No description provided for @eraseReceiptBody.
  ///
  /// In fr, this message translates to:
  /// **'La photo est effacée pour de bon, et aucune dépense n’est enregistrée.'**
  String get eraseReceiptBody;

  /// No description provided for @openReceipts.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{1 reçu à traiter} other{{count} reçus à traiter}}'**
  String openReceipts(int count);

  /// No description provided for @openReceiptsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Reçus à traiter'**
  String get openReceiptsTitle;

  /// No description provided for @openReceiptsHelp.
  ///
  /// In fr, this message translates to:
  /// **'Les reçus en attente sont lus quand Calpay est ouvert et en ligne. Touchez un reçu pour le vérifier ou le remplir.'**
  String get openReceiptsHelp;

  /// No description provided for @noOpenReceipts.
  ///
  /// In fr, this message translates to:
  /// **'Aucun reçu à traiter.'**
  String get noOpenReceipts;

  /// No description provided for @receiptQueued.
  ///
  /// In fr, this message translates to:
  /// **'En attente de lecture'**
  String get receiptQueued;

  /// No description provided for @receiptBeingRead.
  ///
  /// In fr, this message translates to:
  /// **'Lecture en cours…'**
  String get receiptBeingRead;

  /// No description provided for @receiptReady.
  ///
  /// In fr, this message translates to:
  /// **'À vérifier'**
  String get receiptReady;

  /// No description provided for @receiptFailed.
  ///
  /// In fr, this message translates to:
  /// **'Non lu'**
  String get receiptFailed;

  /// No description provided for @receiptTaken.
  ///
  /// In fr, this message translates to:
  /// **'Photo du {day}'**
  String receiptTaken(String day);

  /// No description provided for @receiptTakenTyped.
  ///
  /// In fr, this message translates to:
  /// **'Photo du {day}, {amount} déjà saisis'**
  String receiptTakenTyped(String day, String amount);

  /// No description provided for @receiptIntro.
  ///
  /// In fr, this message translates to:
  /// **'Proposition de l’IA. Aucune dépense n’est enregistrée sans vous.'**
  String get receiptIntro;

  /// No description provided for @receiptUnreadable.
  ///
  /// In fr, this message translates to:
  /// **'L’IA n’a pas pu lire ce reçu. Réessayez, ou remplissez les champs vous-même.'**
  String get receiptUnreadable;

  /// No description provided for @receiptNoTotal.
  ///
  /// In fr, this message translates to:
  /// **'Montant non lu avec certitude : indiquez-le.'**
  String get receiptNoTotal;

  /// No description provided for @receiptNoDay.
  ///
  /// In fr, this message translates to:
  /// **'Date non lue avec certitude : choisissez-la.'**
  String get receiptNoDay;

  /// No description provided for @receiptNoSplit.
  ///
  /// In fr, this message translates to:
  /// **'Les articles lus ne correspondent pas au total : la dépense n’est pas répartie.'**
  String get receiptNoSplit;

  /// No description provided for @saveExpense.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer la dépense'**
  String get saveExpense;

  /// No description provided for @erasePhoto.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la photo'**
  String get erasePhoto;

  /// No description provided for @erasePhotoTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la photo du reçu ?'**
  String get erasePhotoTitle;

  /// No description provided for @erasePhotoBody.
  ///
  /// In fr, this message translates to:
  /// **'La dépense reste. La photo est effacée pour de bon, mais vos anciennes sauvegardes la contiennent encore.'**
  String get erasePhotoBody;

  /// No description provided for @appVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version {number}'**
  String appVersion(String number);

  /// No description provided for @chatIntro.
  ///
  /// In fr, this message translates to:
  /// **'Posez une question sur votre argent : l’IA choisit les chiffres utiles, et Calpay les calcule et les affiche sous la réponse. Vous pouvez aussi écrire vos dépenses, par exemple « Café 1000, parking 500 ».'**
  String get chatIntro;

  /// No description provided for @chatSent.
  ///
  /// In fr, this message translates to:
  /// **'Google reçoit votre message, ces totaux et les noms de vos catégories, comptes et objectifs, jamais vos écritures enregistrées. La discussion disparaît au verrouillage.'**
  String get chatSent;

  /// No description provided for @chatSide.
  ///
  /// In fr, this message translates to:
  /// **'Que voulez-vous faire ?'**
  String get chatSide;

  /// No description provided for @chatQuestion.
  ///
  /// In fr, this message translates to:
  /// **'Question'**
  String get chatQuestion;

  /// No description provided for @chatExampleSpent.
  ///
  /// In fr, this message translates to:
  /// **'Combien ai-je dépensé ce mois-ci ?'**
  String get chatExampleSpent;

  /// No description provided for @chatExampleBudgets.
  ///
  /// In fr, this message translates to:
  /// **'Que reste-t-il sur mes budgets ?'**
  String get chatExampleBudgets;

  /// No description provided for @chatExampleGoals.
  ///
  /// In fr, this message translates to:
  /// **'Où en sont mes objectifs ?'**
  String get chatExampleGoals;

  /// No description provided for @chatField.
  ///
  /// In fr, this message translates to:
  /// **'Question ou liste de dépenses'**
  String get chatField;

  /// No description provided for @chatSend.
  ///
  /// In fr, this message translates to:
  /// **'Envoyer'**
  String get chatSend;

  /// No description provided for @chatSending.
  ///
  /// In fr, this message translates to:
  /// **'Calpay cherche…'**
  String get chatSending;

  /// No description provided for @chatUnusable.
  ///
  /// In fr, this message translates to:
  /// **'L’IA n’a pas donné de réponse utilisable. Posez la question autrement.'**
  String get chatUnusable;

  /// No description provided for @chatByCalpay.
  ///
  /// In fr, this message translates to:
  /// **'{what}, calculé par Calpay'**
  String chatByCalpay(String what);

  /// No description provided for @chatToday.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd’hui'**
  String get chatToday;

  /// No description provided for @chatNet.
  ///
  /// In fr, this message translates to:
  /// **'Solde net'**
  String get chatNet;

  /// No description provided for @chatLeft.
  ///
  /// In fr, this message translates to:
  /// **'Reste, {name}'**
  String chatLeft(String name);

  /// No description provided for @chatNoBudget.
  ///
  /// In fr, this message translates to:
  /// **'Aucun budget'**
  String get chatNoBudget;

  /// No description provided for @chatNoGoal.
  ///
  /// In fr, this message translates to:
  /// **'Aucun objectif'**
  String get chatNoGoal;

  /// No description provided for @chatNoAdvice.
  ///
  /// In fr, this message translates to:
  /// **'Je ne donne pas de conseil en placement. Je peux vous montrer vos propres chiffres.'**
  String get chatNoAdvice;

  /// No description provided for @chatNoChange.
  ///
  /// In fr, this message translates to:
  /// **'Cela ne se fait pas dans la discussion. Corrigez une écriture en l’ouvrant, et passez par le bouton +, Comptes ou Prévoir pour le reste. Ici, je réponds à vos questions et je prépare vos dépenses et revenus, par exemple « Café 1000 ».'**
  String get chatNoChange;

  /// No description provided for @chatPrepared.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{J’ai préparé 1 écriture.} other{J’ai préparé {count} écritures.}} Rien n’est encore enregistré.'**
  String chatPrepared(int count);

  /// No description provided for @chatPreparedTotal.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{J’ai préparé 1 écriture} other{J’ai préparé {count} écritures}}, pour {total}. Rien n’est encore enregistré.'**
  String chatPreparedTotal(int count, String total);

  /// No description provided for @chatReview.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =1{Vérifier l’écriture} other{Vérifier les {count} écritures}}'**
  String chatReview(int count);

  /// No description provided for @chatSaved.
  ///
  /// In fr, this message translates to:
  /// **'C’est enregistré.'**
  String get chatSaved;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
