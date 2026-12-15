---
layout: page
title: Mentions légales
permalink: /mentions-legales/
---

{% assign biz = site.data.author.business %}
{% assign a = site.data.author %}

*Legal notice required for French business websites (loi n° 2004-575 du 21 juin 2004 pour la confiance dans l'économie numérique, art. 6 III).*

## Éditeur du site

- **{{ biz.legal_name }}**, {{ biz.legal_form_long }} ({{ biz.legal_form }}){% if biz.trade_name %}, exerçant sous le nom commercial *{{ biz.trade_name }}*{% endif %}
- Adresse : {{ biz.address_street }}, {{ biz.address_city }}, {{ biz.address_country }}
- SIREN : {{ biz.siren }} — SIRET : {{ biz.siret }}
- Code APE : {{ biz.ape }}
{% if biz.vat_number %}- N° de TVA intracommunautaire : {{ biz.vat_number }}
{% endif %}- E-mail : [{{ a.email }}](mailto:{{ a.email }})
{% if a.phone %}- Téléphone : {{ a.phone }}
{% endif %}

**Directeur de la publication :** {{ biz.legal_name }}

## Hébergement

- GitHub, Inc. (service GitHub Pages)
- 88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, États-Unis
- <https://github.com>

## Données personnelles et cookies

Ce site ne dépose aucun cookie et n'utilise aucun outil de mesure d'audience.
Le CV au format PDF est généré par un service Google Apps Script et mis en cache
temporairement dans le navigateur (sessionStorage) le temps de la visite.
Certaines bibliothèques (Bootstrap, Font Awesome) sont chargées depuis des CDN
publics (jsDelivr, cdnjs), qui reçoivent à ce titre l'adresse IP du visiteur.
Aucune autre donnée personnelle n'est collectée via ce site. Pour toute question,
écrivez à [{{ a.email }}](mailto:{{ a.email }}).

## Propriété intellectuelle

Les contenus de ce site (textes, images, descriptions de projets) sont la
propriété de {{ biz.legal_name }}, sauf mention contraire. Toute reproduction
sans autorisation préalable est interdite.
