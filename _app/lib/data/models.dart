/// Data from https://www.swabud.tech/api/app.json (written by _source/build.py).
library;

String _s(Object? v) => v == null ? '' : v.toString();

class Category {
  final String id, label, short, desc, icon;
  const Category(this.id, this.label, this.short, this.desc, this.icon);
  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(_s(j['id']), _s(j['label']), _s(j['short']), _s(j['desc']), _s(j['icon']));
}

class Province {
  final String id, name;
  const Province(this.id, this.name);
}

class Opp {
  final String slug, title, category, organizer, summary, who, mode, location, region, dates, when;
  final String start, end, deadline, opens, base, cost, benefits, level, link, verified, notes;
  final String modeKey, placeLabel, pay;
  final bool free;
  final List<String> steps, place;
  late final String searchText = [
    title, organizer, summary, who, mode, location, category, level, cost, benefits, placeLabel, pay,
  ].join(' ').toLowerCase();

  Opp({
    required this.slug,
    required this.title,
    required this.category,
    required this.organizer,
    required this.summary,
    required this.who,
    required this.mode,
    required this.location,
    required this.region,
    required this.dates,
    required this.when,
    required this.start,
    required this.end,
    required this.deadline,
    required this.opens,
    required this.base,
    required this.cost,
    required this.benefits,
    required this.level,
    required this.link,
    required this.verified,
    required this.notes,
    required this.modeKey,
    required this.placeLabel,
    required this.pay,
    required this.free,
    required this.steps,
    required this.place,
  });

  factory Opp.fromJson(Map<String, dynamic> j) => Opp(
        slug: _s(j['slug']),
        title: _s(j['title']),
        category: _s(j['category']),
        organizer: _s(j['organizer']),
        summary: _s(j['summary']),
        who: _s(j['who']),
        mode: _s(j['mode']),
        location: _s(j['location']),
        region: _s(j['region']),
        dates: _s(j['dates']),
        when: _s(j['when']),
        start: _s(j['start']),
        end: _s(j['end']),
        deadline: _s(j['deadline']),
        opens: _s(j['opens']),
        base: _s(j['base']).isEmpty ? 'open' : _s(j['base']),
        cost: _s(j['cost']),
        benefits: _s(j['benefits']),
        level: _s(j['level']),
        link: _s(j['link']),
        verified: _s(j['verified']),
        notes: _s(j['notes']),
        modeKey: _s(j['mode_key']),
        placeLabel: _s(j['place_label']),
        pay: _s(j['pay']),
        free: j['free'] == true,
        steps: [for (final x in (j['steps'] as List? ?? const [])) _s(x)],
        place: [for (final x in (j['place'] as List? ?? const [])) _s(x)],
      );

  bool get hasOfficialLink => link.startsWith('http');
  String get webUrl => 'https://www.swabud.tech/opportunities/$slug.html';
}

class PageBlock {
  final bool item; // a list item, else a paragraph
  final String text;
  const PageBlock(this.item, this.text);
}

class PageSection {
  final String heading;
  final List<PageBlock> blocks;
  const PageSection(this.heading, this.blocks);
}

/// A text page of the site (privacy, terms, editorial policy), shown natively in the app.
class SitePage {
  final String title, lead, url;
  final List<PageSection> sections;
  const SitePage(this.title, this.lead, this.url, this.sections);
  factory SitePage.fromJson(Map<String, dynamic> j) => SitePage(
        _s(j['title']),
        _s(j['lead']),
        _s(j['url']),
        [
          for (final sec in (j['sections'] as List? ?? const []))
            PageSection(_s((sec as Map)['h']), [
              for (final b in (sec['blocks'] as List? ?? const []))
                PageBlock((b as Map)['t'] == 'li', _s(b['x'])),
            ]),
        ],
      );
}

class Feed {
  final String built;
  final Map<String, SitePage> pages;
  final String googleClientId;
  final List<Category> categories;
  final List<Province> provinces;
  final List<String> levels;
  final List<Opp> listings;
  final Map<String, dynamic> check;
  final String email;
  final List<MapEntry<String, String>> social;
  late final Map<String, Opp> bySlug = {for (final o in listings) o.slug: o};
  late final Map<String, Category> catById = {for (final c in categories) c.id: c};

  Feed({
    required this.built,
    required this.pages,
    required this.googleClientId,
    required this.categories,
    required this.provinces,
    required this.levels,
    required this.listings,
    required this.check,
    required this.email,
    required this.social,
  });

  factory Feed.fromJson(Map<String, dynamic> j) {
    final site = (j['site'] as Map?)?.cast<String, dynamic>() ?? const {};
    final appCfg = (j['app'] as Map?)?.cast<String, dynamic>() ?? const {};
    return Feed(
      built: _s(j['built']),
      pages: {
        for (final e in ((j['pages'] as Map?) ?? const {}).entries)
          e.key.toString(): SitePage.fromJson((e.value as Map).cast()),
      },
      googleClientId: _s(appCfg['google_client_id']),
      categories: [for (final c in (j['categories'] as List? ?? const [])) Category.fromJson((c as Map).cast())],
      provinces: [
        for (final p in (j['provinces'] as List? ?? const []))
          Province(_s((p as Map)['id']), _s(p['name'])),
      ],
      levels: [for (final l in (j['levels'] as List? ?? const [])) _s(l)],
      listings: [for (final o in (j['listings'] as List? ?? const [])) Opp.fromJson((o as Map).cast())],
      check: (j['check'] as Map?)?.cast<String, dynamic>() ?? const {},
      email: _s(site['email']).isEmpty ? 'info@swabud.tech' : _s(site['email']),
      social: [
        for (final x in (site['social'] as List? ?? const []))
          MapEntry(_s((x as Map)['name']), _s(x['url'])),
      ],
    );
  }

  Category cat(String id) => catById[id] ?? Category(id, id, id, '', 'grid');
}
