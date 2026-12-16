# Politique de sécurité

Sésame modifie le démarrage et les partitions d'un PC, avec les droits administrateur. La sécurité de ses utilisateurs est donc prioritaire.

## Versions suivies

Seule la dernière version publiée reçoit des correctifs de sécurité.

## Signaler une faille

**N'ouvrez pas de ticket public.** Utilisez le signalement privé de GitHub :
onglet **Security** du dépôt, puis **Report a vulnerability**
(<https://github.com/Brj04/sesame/security/advisories/new>).

Indiquez si possible : la version de Sésame, le système utilisé, les étapes pour reproduire le problème et son impact. Vous recevrez une réponse sous 7 jours. Une fois la correction publiée, vous serez crédité si vous le souhaitez.

## Ce que fait Sésame pour limiter les risques

- Les images du catalogue sont téléchargées depuis les sites officiels en **HTTPS** et vérifiées par **SHA-256** avant usage.
- Aucune partition existante n'est effacée : Sésame utilise de l'espace libre ou réduit une partition NTFS avec les outils de Windows.
- En cas d'échec, les modifications sont annulées automatiquement (Windows).
- Les partitions créées sont identifiées par leur GUID et leur étiquette `SESAME` avant toute suppression.
- Aucune donnée n'est envoyée ailleurs que vers les serveurs officiels des distributions.
