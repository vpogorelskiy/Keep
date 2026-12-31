# Politique de confidentialité

Dernière mise à jour : 31 décembre 2026

Keep: Family Budget (« l’app ») est une app de suivi des dépenses et des revenus pour iPhone, créée par Vyacheslav Pogorelskiy (« je »). Cette politique explique ce qu’il advient de vos données lorsque vous utilisez l’app.

## En bref

- Vos données financières restent sur votre appareil ou dans votre propre iCloud. Je n’exploite aucun serveur qui les collecte, et je ne peux pas les voir.
- Vous n’avez pas besoin de compte pour l’app.
- L’app ne contient aucune publicité et ne vous suit pas.
- Les statistiques d’utilisation et les rapports de plantage sont facultatifs. Ils restent désactivés tant que vous n’avez pas donné votre accord, et vous pouvez les désactiver à tout moment.

## Vos données financières

Les transactions, comptes, catégories, budgets et tout ce que vous saisissez sont stockés sur votre appareil. Si vous sauvegardez votre appareil, par exemple sur iCloud, la sauvegarde peut les inclure. C’est Apple qui gère cette sauvegarde.

Avant que vos données ne soient remplacées, par exemple quand vous ouvrez un autre espace, l’app en garde une copie sur votre appareil pendant 30 jours. Si l’app a dû réparer un fichier endommagé, une sauvegarde de l’ancien fichier peut rester sur votre appareil jusqu’à ce que vous supprimiez l’app.

Vous pouvez exporter vos transactions dans un fichier à tout moment. Ce que devient ce fichier ne dépend que de vous.

### iCloud et partage

Un espace est le fichier qui contient vos données financières. Si vous le partagez, l’app le place dans votre propre iCloud Drive ou à un autre endroit de votre choix. Dans iCloud Drive, Apple le stocke et le synchronise conformément à l’[Engagement de confidentialité d’Apple](https://www.apple.com/legal/privacy/).

Toutes les personnes que vous invitez peuvent voir et modifier tout le contenu de l’espace. Elles peuvent aussi en garder une copie. Si vous quittez un espace dont vous êtes propriétaire, les personnes que vous avez invitées conservent leur accès jusqu’à ce que vous arrêtiez de partager le fichier dans l’app Fichiers.

### Supprimer vos données

- **Réglages › Effacer les données** supprime de l’appareil vos transactions, comptes, catégories et favoris, ainsi que les copies de 30 jours. Un fichier dans iCloud Drive n’est pas supprimé : supprimez-le dans l’app Fichiers.
- **Supprimer l’app** efface tout ce qu’elle a stocké sur l’appareil. Les fichiers dans iCloud Drive et les sauvegardes de l’appareil restent jusqu’à ce que vous les supprimiez.

## Autorisations

L’app ne demande une autorisation que pour la fonction qui en a besoin. Vous pouvez modifier vos réponses dans les Réglages de l’iPhone.

- **Microphone et reconnaissance vocale :** pour ajouter une transaction à la voix. La parole est reconnue sur votre appareil lorsqu’il prend en charge votre langue. Sinon, Apple reçoit l’enregistrement et le convertit en texte. Sur Android, le service de reconnaissance vocale de votre téléphone, par exemple celui de Google, peut recevoir l’enregistrement. L’app ne conserve pas l’enregistrement.
- **Face ID :** pour déverrouiller l’app, si vous activez l’option Verrouillage de l’app. Apple vérifie votre visage ; l’app apprend seulement s’il y a correspondance. Sur Android, votre téléphone vérifie votre empreinte digitale, votre visage ou le verrouillage de l’écran ; l’app apprend seulement s’il y a correspondance.
- **Notifications :** pour vous informer des brouillons enregistrés et vous rappeler les paiements récurrents. Elles sont créées sur votre appareil.

Deux autres fonctions s’appuient sur d’autres éléments de votre iPhone :

- **Siri :** lorsque vous ajoutez une transaction avec Siri, Apple traite votre demande.
- **Apple Pay :** si vous le configurez, l’app Raccourcis transmet à l’app le montant, le commerce et le nom de la carte de chaque paiement en magasin. L’app les enregistre sur votre appareil sous forme de brouillon. Si vous confirmez le brouillon, il fait désormais partie de votre espace.

## Autres services

Ces services ne dépendent pas de votre choix concernant les statistiques d’utilisation.

- **Taux de change :** l’app les télécharge depuis [ExchangeRate-API](https://www.exchangerate-api.com), généralement une fois par jour et lorsque vous changez votre devise par défaut. La requête contient le code de votre devise par défaut, par exemple EUR. Comme pour toute requête sur Internet, le fournisseur peut voir votre adresse IP. Il ne reçoit aucune de vos données financières.
- **Pourboires :** si vous laissez un pourboire, Apple traite le paiement conformément à sa propre politique de confidentialité. Je ne reçois ni votre nom ni vos informations de paiement.
- **Rapports de plantage d’Apple :** si vous avez accepté, dans les Réglages de l’iPhone, de partager des données d’analyse avec les développeurs d’apps, Apple peut m’envoyer des rapports de plantage et des chiffres d’utilisation de l’app. Vous pouvez désactiver cette option au même endroit. Sur Android, Google Play peut me montrer des rapports de plantage de l’app si vous avez accepté de partager des données d’utilisation et de diagnostic avec Google. Vous pouvez désactiver cette option dans les paramètres du téléphone.

Si vous m’envoyez un e-mail, je reçois votre adresse et ce que vous écrivez. L’app y ajoute sa version, votre version d’iOS et le modèle de votre appareil, que vous pouvez supprimer avant l’envoi. Je ne les utilise que pour vous répondre, et je les supprime si vous me le demandez.

## Statistiques d’utilisation et rapports de plantage

À la première ouverture, l’app vous demande si vous souhaitez partager les statistiques d’utilisation et les rapports de plantage. Rien n’est envoyé tant que vous ne choisissez pas **Partager**. L’app fonctionne de la même façon dans les deux cas.

Ils me montrent quelles fonctions les gens utilisent et où l’app rencontre des erreurs. Pour cela, j’utilise deux services de Google, Firebase Analytics et Firebase Crashlytics.

**Ce qui est envoyé si vous acceptez :**

- les écrans que vous ouvrez et les fonctions que vous utilisez ;
- les erreurs et les plantages : le type d’erreur et l’endroit de l’app où elle s’est produite ;
- le modèle de votre appareil, la version d’iOS ou d’Android, la version de l’app, la langue et le type de connexion réseau ;
- une localisation approximative, comme votre ville, que Google déduit de votre adresse IP. L’app n’utilise pas la localisation de votre appareil ;
- si vous laissez un pourboire : quel pourboire, combien, et si l’achat a abouti. Le suivi des achats propre à Google peut y ajouter le prix ;
- des identifiants aléatoires que Firebase crée pour cette installation de l’app. Ils ne sont pas partagés avec d’autres apps et ne contiennent pas votre nom.

**Ce qui n’est jamais envoyé :** les montants et descriptions de vos transactions, les noms de vos comptes, catégories, tags et espaces, ni le fichier contenant vos données.

L’app n’utilise pas l’identifiant publicitaire. Les données ne sont ni vendues, ni utilisées à des fins publicitaires, ni combinées avec des données d’autres entreprises pour vous suivre.

**Qui les traite :** Google, pour mon compte et conformément à ses conditions relatives au traitement des données, qui l’obligent à protéger les données. Google peut les traiter en dehors de votre pays, y compris aux États-Unis. Consultez [Confidentialité et sécurité dans Firebase](https://firebase.google.com/support/privacy) et les [Règles de confidentialité de Google](https://policies.google.com/privacy).

**Durée de conservation :** les données sur l’utilisation de l’app pendant 2 mois, les rapports de plantage pendant 90 jours. Ensuite, Google les supprime, et seuls subsistent des totaux qui ne peuvent pas être rattachés à un appareil.

**Base légale :** votre consentement (dans l’EEE et au Royaume-Uni, article 6, paragraphe 1, point a), du RGPD).

**Comment arrêter :** désactivez **Partager les statistiques** dans Réglages › À propos. L’envoi s’arrête immédiatement, l’app réinitialise son identifiant de statistiques, et les rapports de plantage qui n’ont pas encore été envoyés sont supprimés. Ce qui a été envoyé auparavant est conservé pendant les durées indiquées ci-dessus.

## Vos droits

Selon l’endroit où vous vivez, vous pouvez demander à consulter, corriger ou supprimer les données personnelles que je détiens à votre sujet, vous opposer à leur utilisation ou introduire une réclamation auprès de votre autorité de protection des données. Écrivez à l’adresse ci-dessous.

Je n’ai pas accès à vos données financières : c’est donc vous qui les gérez dans l’app. Les statistiques d’utilisation et les rapports de plantage ne contiennent pas votre nom, donc en général je ne peux pas savoir lesquels sont les vôtres.

## Enfants

L’app ne s’adresse pas aux enfants, et je ne collecte pas sciemment de données personnelles auprès d’eux.

## Modifications

Si cette politique change, la nouvelle version apparaît ici avec une nouvelle date.

## Contact

Vyacheslav Pogorelskiy, [support.keepapp@gmail.com](mailto:support.keepapp@gmail.com)
