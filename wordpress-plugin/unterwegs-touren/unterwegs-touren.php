<?php
/**
 * Plugin Name: Unterwegs – Touren
 * Description: Zeigt Touren aus der Unterwegs-App an: Karte (swisstopo), Höhenprofil, Tour-Steckbrief, Fotos und GPX-Download. Trägt alle Touren automatisch in beide Karten auf der Startseite ein und zeigt die Bildergalerien aller Beiträge im Unterwegs-Stil. Shortcode: [unterwegs_tour]
 * Version: 1.9.1
 * Author: howeverto.me
 * License: GPLv2 or later
 * Text Domain: unterwegs-touren
 */

if (!defined('ABSPATH')) {
    exit;
}

define('UNTERWEGS_VERSION', '1.9.1');

/* ------------------------------------------------------------------ *
 * 1. Felder, die die App über die REST-API befüllt
 * ------------------------------------------------------------------ */
add_action('init', function () {
    $fields = ['unterwegs_track', 'unterwegs_stats', 'unterwegs_photos', 'unterwegs_difficulty', 'unterwegs_type', 'unterwegs_info'];
    foreach ($fields as $key) {
        register_post_meta('post', $key, [
            'type'          => 'string',
            'single'        => true,
            'show_in_rest'  => true,
            'auth_callback' => function () {
                return current_user_can('edit_posts');
            },
        ]);
    }
});

function unterwegs_json_meta($post_id, $key) {
    $raw = get_post_meta($post_id, $key, true);
    if (!$raw) {
        return null;
    }
    $data = json_decode($raw, true);
    return is_array($data) ? $data : null;
}

/* ------------------------------------------------------------------ *
 * 1b. Kopf wie bei den eigenen Beiträgen:  [unterwegs_kopf]
 *     Überschrift (zweifarbig) · Tour-Steckbrief · schwarze Info-Leiste
 *     Die Stile für .aheto-heading und .tour-info kommen vom Theme/Child-Theme.
 * ------------------------------------------------------------------ */
add_shortcode('unterwegs_kopf', 'unterwegs_render_head');

function unterwegs_enqueue_style() {
    wp_enqueue_style('unterwegs', plugins_url('assets/unterwegs.css', __FILE__), [], UNTERWEGS_VERSION);
}

function unterwegs_fmt($n) {
    return number_format((float) $n, 0, '.', "'");
}

function unterwegs_render_head($atts = []) {
    $atts    = shortcode_atts(['id' => 0], $atts, 'unterwegs_kopf');
    $post_id = $atts['id'] ? (int) $atts['id'] : get_the_ID();
    if (!$post_id) {
        return '';
    }
    unterwegs_enqueue_style();
    $track = unterwegs_json_meta($post_id, 'unterwegs_track') ?: [];
    $stats = unterwegs_json_meta($post_id, 'unterwegs_stats') ?: [];
    $info  = unterwegs_json_meta($post_id, 'unterwegs_info') ?: [];
    $type  = unterwegs_map_type($post_id);
    $diff  = (string) get_post_meta($post_id, 'unterwegs_difficulty', true);
    $title = get_the_title($post_id);

    // Überschrift: letztes Wort orange (wie „Abenteuer <span>Buochserhorn</span>“)
    $headline = !empty($info['headline']) ? $info['headline'] : $title;
    $words    = preg_split('/\s+/', trim($headline));
    if (count($words) > 1) {
        $last = array_pop($words);
        $h    = esc_html(implode(' ', $words)) . ' <span>' . esc_html($last) . '</span>';
    } else {
        $h = '<span>' . esc_html($headline) . '</span>';
    }
    $badge = ['hike' => '🥾 Wanderung', 'moto' => '🏍️ Motorradtour', 'trip' => '🌴 Unterwegs'][$type];

    $boxes = [];
    if (!empty($stats['distance_m'])) {
        $boxes['Kilometer'] = number_format($stats['distance_m'] / 1000, 1, '.', "'");
    }
    if (!empty($stats['ascent_m'])) {
        $boxes['Höhenmeter'] = unterwegs_fmt($stats['ascent_m']);
    }
    if (count($track) >= 2 && !empty($stats['max_ele'])) {
        $boxes['Höchster Punkt'] = unterwegs_fmt($stats['max_ele']) . ' m';
    }
    if (!empty($stats['moving_s'])) {
        $boxes[$type === 'moto' ? 'Fahrzeit' : 'Gehzeit'] = unterwegs_hours($stats['moving_s']);
    }
    if (!empty($stats['steps'])) {
        $boxes['Schritte'] = unterwegs_fmt($stats['steps']);
    }

    $months = ['Januar','Februar','März','April','Mai','Juni','Juli','August','September','Oktober','November','Dezember'];
    $start  = !empty($stats['start']) ? strtotime($stats['start']) : get_post_time('U', false, $post_id);
    $wann   = $months[(int) date('n', $start) - 1] . ' ' . date('Y', $start);
    $unterwegs = ['hike' => 'Zu Fuss', 'moto' => 'Mit dem Töff', 'trip' => 'Unterwegs'][$type];
    $diff_lbl  = ['T1' => 'T1 · Wandern', 'T2' => 'T2 · Bergwandern', 'T3' => 'T3 · anspruchsvoll', 'T4' => 'T4 · Alpinwandern', 'T5' => 'T5 · Alpin', 'T6' => 'T6 · Alpin schwierig'];

    $bar = [
        'Ziel'      => [$info['ziel'] ?? '', $info['ziel_sub'] ?? (!empty($stats['max_ele']) && count($track) >= 2 ? unterwegs_fmt($stats['max_ele']) . ' m' : '')],
        'Wann'      => [$wann, $info['wann_sub'] ?? ''],
        'Unterwegs' => [$unterwegs, $info['unterwegs_sub'] ?? ($diff_lbl[$diff] ?? '')],
        'Highlight' => [$info['highlight'] ?? '', $info['highlight_sub'] ?? ''],
    ];

    ob_start();
    ?>
    <div class="uw-head">
        <div class="aheto-heading aheto-heading--main">
            <h2 class="aheto-heading__title"><?php echo $h; // escaped above ?></h2>
            <?php if (!empty($info['subtitle'])) : ?>
                <p class="aheto-heading__desc"><?php echo esc_html($info['subtitle']); ?></p>
            <?php endif; ?>
        </div>

        <div class="uw-sb">
            <div class="uw-sb-top">
                <div>
                    <span class="uw-sb-kicker">Tour-Steckbrief</span>
                    <h3 class="uw-sb-title"><?php echo esc_html(!empty($info['ziel']) ? $info['ziel'] : $title); ?></h3>
                    <?php if (!empty($info['route'])) : ?><div class="uw-sb-route"><?php echo esc_html($info['route']); ?></div><?php endif; ?>
                </div>
                <div class="uw-sb-type"><?php echo esc_html($badge); ?></div>
            </div>
            <?php if ($boxes) : ?>
                <div class="uw-sb-stats">
                    <?php foreach ($boxes as $label => $value) : ?>
                        <div><b><?php echo esc_html($value); ?></b><span><?php echo esc_html($label); ?></span></div>
                    <?php endforeach; ?>
                </div>
            <?php endif; ?>
            <?php if (count($track) >= 2) echo unterwegs_profile_svg($track); ?>
        </div>

        <div class="tour-info">
            <?php foreach ($bar as $label => $v) : if ($v[0] === '') continue; ?>
                <div><span class="tour-info__label"><?php echo esc_html($label); ?></span><span class="tour-info__value"><?php echo esc_html($v[0]); ?><?php if ($v[1] !== '') : ?> <small><?php echo esc_html($v[1]); ?></small><?php endif; ?></span></div>
            <?php endforeach; ?>
        </div>
    </div>
    <?php
    return ob_get_clean();
}

/* ------------------------------------------------------------------ *
 * 2. Shortcode [unterwegs_tour]
 * ------------------------------------------------------------------ */
add_shortcode('unterwegs_tour', 'unterwegs_render_tour');

function unterwegs_render_tour($atts = []) {
    $atts    = shortcode_atts(['id' => 0], $atts, 'unterwegs_tour');
    $post_id = $atts['id'] ? (int) $atts['id'] : get_the_ID();
    if (!$post_id) {
        return '';
    }

    $track  = unterwegs_json_meta($post_id, 'unterwegs_track') ?: [];
    $stats  = unterwegs_json_meta($post_id, 'unterwegs_stats') ?: [];
    $photos = unterwegs_json_meta($post_id, 'unterwegs_photos') ?: [];
    $diff   = (string) get_post_meta($post_id, 'unterwegs_difficulty', true);

    $has_track = count($track) >= 2;
    if (!$has_track && !$stats) {
        return '';
    }

    wp_enqueue_style('leaflet', 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.css', [], '1.9.4');
    wp_enqueue_script('leaflet', 'https://unpkg.com/leaflet@1.9.4/dist/leaflet.js', [], '1.9.4', true);
    wp_enqueue_style('unterwegs', plugins_url('assets/unterwegs.css', __FILE__), [], UNTERWEGS_VERSION);
    wp_enqueue_script('unterwegs', plugins_url('assets/unterwegs.js', __FILE__), ['leaflet'], UNTERWEGS_VERSION, true);

    $map_data = [
        'track'  => array_map(function ($p) {
            return [(float) $p[0], (float) $p[1]];
        }, $track),
        'photos' => array_values(array_filter(array_map(function ($p) {
            if (!isset($p['lat'], $p['lon']) || $p['lat'] === null) {
                return null;
            }
            $thumb = !empty($p['id']) ? wp_get_attachment_image_url((int) $p['id'], 'medium') : '';
            return [
                'lat'     => (float) $p['lat'],
                'lon'     => (float) $p['lon'],
                'thumb'   => $thumb ?: (isset($p['url']) ? esc_url_raw($p['url']) : ''),
                'full'    => isset($p['url']) ? esc_url_raw($p['url']) : '',
                'caption' => isset($p['caption']) ? wp_strip_all_tags($p['caption']) : '',
            ];
        }, $photos))),
    ];

    $labels = [
        'T1' => 'T1 Wandern', 'T2' => 'T2 Bergwandern', 'T3' => 'T3 anspruchsvolles Bergwandern',
        'T4' => 'T4 Alpinwandern', 'T5' => 'T5 anspruchsvolles Alpinwandern', 'T6' => 'T6 schwieriges Alpinwandern',
    ];

    $items = [];
    if (isset($stats['distance_m'])) {
        $items['Distanz'] = number_format($stats['distance_m'] / 1000, 1, '.', "'") . ' km';
    }
    if (!empty($stats['ascent_m'])) {
        $items['Aufstieg'] = number_format($stats['ascent_m'], 0, '.', "'") . ' m';
    }
    if (!empty($stats['descent_m'])) {
        $items['Abstieg'] = number_format($stats['descent_m'], 0, '.', "'") . ' m';
    }
    if (!empty($stats['calories'])) {
        $items['Kalorien'] = number_format($stats['calories'], 0, '.', "'") . ' kcal';
    }
    if (!empty($stats['moving_s'])) {
        $items['Gehzeit'] = unterwegs_hours($stats['moving_s']);
    }
    if (!empty($stats['steps'])) {
        $items['Schritte'] = number_format($stats['steps'], 0, '.', "'");
    }
    if ($has_track && isset($stats['max_ele'])) {
        $items['Höchster Punkt'] = number_format($stats['max_ele'], 0, '.', "'") . ' m ü. M.';
    }
    if ($diff && isset($labels[$diff])) {
        $items['Schwierigkeit'] = $labels[$diff];
    }

    $map_id   = 'unterwegs-map-' . $post_id . '-' . wp_rand(1000, 9999);
    $gpx_url  = add_query_arg('unterwegs_gpx', $post_id, home_url('/'));
    $content  = (string) get_post_field('post_content', $post_id);
    $old_post = strpos($content, 'unterwegs_kopf') === false;

    ob_start();
    if ($old_post) {
        echo unterwegs_render_head(['id' => $post_id]);
    }
    ?>
    <div class="unterwegs-tour">
        <?php if ($has_track) : ?>
        <div class="uw-card">
            <span class="uw-sb-kicker">Die Route</span>
            <div id="<?php echo esc_attr($map_id); ?>" class="unterwegs-map"></div>
            <script type="application/json" class="unterwegs-data" data-map="<?php echo esc_attr($map_id); ?>">
                <?php echo wp_json_encode($map_data, JSON_HEX_TAG | JSON_HEX_AMP | JSON_UNESCAPED_SLASHES); ?>
            </script>
        </div>
        <?php endif; ?>

        <?php
        $gallery = array_values(array_filter(array_map(function ($p) {
            if (empty($p['id']) && empty($p['url'])) return null;
            $full  = !empty($p['id']) ? wp_get_attachment_image_url((int) $p['id'], 'full') : $p['url'];
            $thumb = !empty($p['id']) ? wp_get_attachment_image_url((int) $p['id'], 'large') : $p['url'];
            return [
                'full'    => $full ?: $p['url'],
                'thumb'   => $thumb ?: $p['url'],
                'caption' => $p['caption'] ?? '',
                'lat'     => isset($p['lat']) && $p['lat'] !== null ? (float) $p['lat'] : null,
                'lon'     => isset($p['lon']) && $p['lon'] !== null ? (float) $p['lon'] : null,
            ];
        }, $photos)));
        echo unterwegs_gallery_html($gallery);
        ?>
    </div>
    <?php
    return ob_get_clean();
}

/* ------------------------------------------------------------------ *
 * 2b. Galerie im Unterwegs-Stil („Bilder von unterwegs · N Momente“)
 *     $gallery: Liste aus ['full','thumb','caption','lat','lon']
 * ------------------------------------------------------------------ */
function unterwegs_gallery_html($gallery) {
    $gallery = array_values(array_filter((array) $gallery, function ($g) {
        return !empty($g['full']) || !empty($g['thumb']);
    }));
    if (!$gallery) {
        return '';
    }
    wp_enqueue_style('unterwegs', plugins_url('assets/unterwegs.css', __FILE__), [], UNTERWEGS_VERSION);
    wp_enqueue_script('unterwegs-gallery', plugins_url('assets/gallery.js', __FILE__), [], UNTERWEGS_VERSION, true);
    $total = count($gallery);
    // Reihen-Vorlagen (6 Spalten), lückenlos: A big+tall · B 3×sq · C wide+sq · D sq+wide
    $rows   = [['big', 'tall'], ['sq', 'sq', 'sq'], ['wide', 'sq'], ['sq', 'sq', 'sq'], ['sq', 'wide']];
    $layout = [];
    $r      = 0;
    while (count($layout) < $total) {
        $left = $total - count($layout);
        if ($left === 1) {
            $layout[] = 'full';
        } elseif ($left === 2) {
            $layout[] = 'half';
            $layout[] = 'half';
        } else {
            $row = $rows[$r % count($rows)];
            if (count($row) > $left) $row = ['sq', 'sq', 'sq'];
            $layout = array_merge($layout, $row);
            $r++;
        }
    }
    ob_start();
    ?>
    <section class="uw-gal" data-uw-gallery>
        <header class="uw-gal__head">
            <div>
                <span class="uw-sb-kicker">Bilder von unterwegs</span>
                <h3 class="uw-gal__title"><?php echo (int) $total; ?> <?php echo $total === 1 ? 'Moment' : 'Momente'; ?></h3>
            </div>
            <?php if ($total > 1) : ?>
                <button type="button" class="uw-gal__play" data-uw-play>
                    <span>▶</span> Diashow
                </button>
            <?php endif; ?>
        </header>
        <div class="uw-gal__grid">
            <?php foreach ($gallery as $i => $g) :
                $full = $g['full'] ?: $g['thumb'];
                $thumb = $g['thumb'] ?: $g['full'];
                $cap = isset($g['caption']) ? (string) $g['caption'] : '';
                $lat = isset($g['lat']) ? $g['lat'] : null;
                $lon = isset($g['lon']) ? $g['lon'] : null; ?>
                <a href="<?php echo esc_url($full); ?>"
                   class="uw-gallery__item uw-gal__item uw-gal__item--<?php echo esc_attr($layout[$i]); ?>"
                   style="--d:<?php echo (int) (($i % 8) * 70); ?>ms"
                   data-caption="<?php echo esc_attr($cap); ?>"
                   data-thumb="<?php echo esc_url($thumb); ?>"
                   <?php if ($lat !== null) : ?>data-lat="<?php echo esc_attr($lat); ?>" data-lon="<?php echo esc_attr($lon); ?>"<?php endif; ?>
                   data-elementor-open-lightbox="no">
                    <img src="<?php echo esc_url($thumb); ?>" alt="<?php echo esc_attr(!empty($g['alt']) ? $g['alt'] : $cap); ?>" loading="lazy" class="no-lazyload skip-lazy" data-skip-lazy="1">
                    <span class="uw-gal__shade"></span>
                    <span class="uw-gal__num"><?php echo str_pad((string) ($i + 1), 2, '0', STR_PAD_LEFT); ?></span>
                    <?php if ($cap !== '' || $lat !== null) : ?>
                        <span class="uw-gal__cap">
                            <?php if ($lat !== null) : ?><i>📍</i><?php endif; ?>
                            <?php echo esc_html($cap); ?>
                        </span>
                    <?php endif; ?>
                </a>
            <?php endforeach; ?>
        </div>
    </section>
    <?php
    return ob_get_clean();
}

/** Galerie-Einträge aus Mediathek-IDs */
function unterwegs_gallery_from_ids($ids) {
    $out = [];
    foreach ((array) $ids as $id) {
        $id = (int) $id;
        if (!$id) continue;
        $full  = wp_get_attachment_image_url($id, 'full');
        if (!$full) continue;
        $out[] = [
            'full'    => $full,
            'thumb'   => wp_get_attachment_image_url($id, 'large') ?: $full,
            'caption' => wp_strip_all_tags((string) wp_get_attachment_caption($id)),
            'alt'     => (string) get_post_meta($id, '_wp_attachment_image_alt', true),
            'lat'     => null,
            'lon'     => null,
        ];
    }
    return $out;
}

/* Shortcode für Beiträge ohne Elementor:  [unterwegs_galerie ids="12,34,56"] */
add_shortcode('unterwegs_galerie', function ($atts) {
    $atts = shortcode_atts(['ids' => ''], $atts, 'unterwegs_galerie');
    return unterwegs_gallery_html(unterwegs_gallery_from_ids(array_filter(array_map('intval', explode(',', $atts['ids'])))));
});

/* Bestehende Beiträge: die Theme-Galerie (Elementor-Widget „aheto_media“)
   wird in Beiträgen automatisch im Unterwegs-Stil ausgegeben.
   Reihenfolge und Bilder bleiben wie im Elementor-Editor eingestellt. */
add_filter('elementor/widget/render_content', function ($content, $widget) {
    if (!is_object($widget) || $widget->get_name() !== 'aheto_media') {
        return $content;
    }
    if (get_post_type() !== 'post' || !apply_filters('unterwegs_replace_theme_gallery', true)) {
        return $content;
    }
    $settings = $widget->get_settings();
    $items    = isset($settings['noize_image']) && is_array($settings['noize_image']) ? $settings['noize_image'] : [];
    $ids      = array_map(function ($i) { return is_array($i) && isset($i['id']) ? (int) $i['id'] : 0; }, $items);
    $html     = unterwegs_gallery_html(unterwegs_gallery_from_ids($ids));
    return $html !== '' ? $html : $content;
}, 10, 2);

function unterwegs_hours($seconds) {
    $h = floor($seconds / 3600);
    $m = floor(($seconds % 3600) / 60);
    return sprintf('%d:%02d h', $h, $m);
}

function unterwegs_distance($a, $b) {
    $r    = 6371000;
    $dlat = deg2rad($b[0] - $a[0]);
    $dlon = deg2rad($b[1] - $a[1]);
    $x    = sin($dlat / 2) ** 2 + cos(deg2rad($a[0])) * cos(deg2rad($b[0])) * sin($dlon / 2) ** 2;
    return 2 * $r * atan2(sqrt($x), sqrt(1 - $x));
}

/* Höhenprofil als SVG – kein JavaScript nötig */
function unterwegs_profile_svg($track) {
    $w = 800; $h = 170; $left = 50; $bottom = 24; $top = 10;
    $xs = [0.0]; $ys = [];
    foreach ($track as $i => $p) {
        $ys[] = isset($p[2]) ? (float) $p[2] : 0.0;
        if ($i > 0) {
            $xs[] = end($xs) + unterwegs_distance($track[$i - 1], $p);
        }
    }
    $max_x = max(end($xs), 1);
    $min_y = min($ys); $max_y = max($ys);
    if ($max_y - $min_y < 50) {
        $mid = ($max_y + $min_y) / 2; $min_y = $mid - 25; $max_y = $mid + 25;
    }
    $pw = $w - $left - 10; $ph = $h - $bottom - $top;
    $pts = [];
    $n = count($xs);
    $step = max(1, (int) ceil($n / 600));
    for ($i = 0; $i < $n; $i += $step) {
        $pts[] = round($left + $xs[$i] / $max_x * $pw, 1) . ',' . round($top + $ph - ($ys[$i] - $min_y) / ($max_y - $min_y) * $ph, 1);
    }
    $pts[] = round($left + $pw, 1) . ',' . round($top + $ph - ($ys[$n - 1] - $min_y) / ($max_y - $min_y) * $ph, 1);
    $line = implode(' ', $pts);
    $area = $left . ',' . ($top + $ph) . ' ' . $line . ' ' . ($left + $pw) . ',' . ($top + $ph);
    $km   = number_format($max_x / 1000, 1, '.', "'");

    return sprintf(
        '<figure class="unterwegs-profile"><svg viewBox="0 0 %1$d %2$d" role="img" aria-label="Höhenprofil">' .
        '<polygon points="%3$s" class="area"/><polyline points="%4$s" class="line"/>' .
        '<line x1="%5$d" y1="%6$d" x2="%7$d" y2="%6$d" class="axis"/>' .
        '<text x="%8$d" y="%9$d" text-anchor="end">%10$s m</text>' .
        '<text x="%8$d" y="%6$d" text-anchor="end">%11$s m</text>' .
        '<text x="%5$d" y="%12$d">0 km</text>' .
        '<text x="%7$d" y="%12$d" text-anchor="end">%13$s km</text>' .
        '</svg><figcaption>Höhenprofil</figcaption></figure>',
        $w, $h, esc_attr($area), esc_attr($line),
        $left, $top + $ph, $left + $pw,
        $left - 6, $top + 10, round($max_y), round($min_y),
        $h - 6, esc_html($km)
    );
}

/* ------------------------------------------------------------------ *
 * 3. GPX-Download: /?unterwegs_gpx=<Beitrags-ID>
 * ------------------------------------------------------------------ */
add_action('template_redirect', function () {
    if (empty($_GET['unterwegs_gpx'])) {
        return;
    }
    $post_id = absint($_GET['unterwegs_gpx']);
    $post    = get_post($post_id);
    if (!$post || ($post->post_status !== 'publish' && !current_user_can('edit_post', $post_id))) {
        status_header(404);
        exit;
    }
    $track = unterwegs_json_meta($post_id, 'unterwegs_track');
    if (!$track) {
        status_header(404);
        exit;
    }
    $name = sanitize_title($post->post_title) ?: 'tour-' . $post_id;
    header('Content-Type: application/gpx+xml; charset=utf-8');
    header('Content-Disposition: attachment; filename="' . $name . '.gpx"');

    echo '<?xml version="1.0" encoding="UTF-8"?>' . "\n";
    echo '<gpx version="1.1" creator="Unterwegs – howeverto.me" xmlns="http://www.topografix.com/GPX/1/1">' . "\n";
    echo '<metadata><name>' . esc_html($post->post_title) . '</name><link href="' . esc_url(get_permalink($post)) . '"/></metadata>' . "\n";
    echo '<trk><name>' . esc_html($post->post_title) . '</name><trkseg>' . "\n";
    foreach ($track as $p) {
        printf(
            '<trkpt lat="%s" lon="%s"><ele>%s</ele></trkpt>' . "\n",
            esc_attr((float) $p[0]), esc_attr((float) $p[1]), esc_html(isset($p[2]) ? (float) $p[2] : 0)
        );
    }
    echo '</trkseg></trk></gpx>';
    exit;
});


/* ------------------------------------------------------------------ *
 * 4. Startseiten-Karte: alle Touren als Linien
 *    Daten:  /?rest_route=/unterwegs/v1/map
 *    Karte:  im Elementor-HTML-Widget in init() nach TRACKS.forEach(addTrack);
 *            die Zeile  if(window.UnterwegsMap) UnterwegsMap.add(map, layers, COLORS, pop);
 * ------------------------------------------------------------------ */
function unterwegs_map_type($post_id) {
    $t = (string) get_post_meta($post_id, 'unterwegs_type', true);
    if (in_array($t, ['moto', 'hike', 'trip'], true)) {
        return $t;
    }
    $slugs = wp_get_post_categories($post_id, ['fields' => 'slugs']);
    foreach ((array) $slugs as $slug) {
        if (strpos($slug, 'motorrad') !== false) return 'moto';
        if (strpos($slug, 'urlaub') !== false) return 'trip';
    }
    return 'hike';
}

function unterwegs_map_data() {
    $cached = get_transient('unterwegs_map_data');
    if ($cached !== false) {
        return $cached;
    }
    $q = new WP_Query([
        'post_type'      => 'post',
        'post_status'    => 'publish',
        'posts_per_page' => -1,
        'meta_key'       => 'unterwegs_track',
        'meta_compare'   => 'EXISTS',
        'no_found_rows'  => true,
        'fields'         => 'ids',
    ]);
    $out = [];
    foreach ($q->posts as $id) {
        $track = unterwegs_json_meta($id, 'unterwegs_track');
        if (!$track || count($track) < 2) {
            continue;
        }
        $step = max(1, (int) ceil(count($track) / 300)); // leicht für die Übersichtskarte
        $pts  = [];
        for ($i = 0; $i < count($track); $i += $step) {
            $pts[] = [round((float) $track[$i][0], 5), round((float) $track[$i][1], 5)];
        }
        $last  = end($track);
        $pts[] = [round((float) $last[0], 5), round((float) $last[1], 5)];
        $stats = unterwegs_json_meta($id, 'unterwegs_stats') ?: [];
        $year  = !empty($stats['start']) ? substr($stats['start'], 0, 4) : get_the_date('Y', $id);
        $info  = unterwegs_json_meta($id, 'unterwegs_info') ?: [];
        $first = $track[0];
        $out[] = [
            'z'   => !empty($info['ziel']) ? wp_strip_all_tags($info['ziel']) : '',
            's'   => [round((float) $first[0], 4), round((float) $first[1], 4)],
            'd'   => get_post_time('U', true, $id),
            'n'   => html_entity_decode(get_the_title($id), ENT_QUOTES, 'UTF-8'),
            't'   => unterwegs_map_type($id),
            'y'   => $year,
            'l'   => wp_make_link_relative(get_permalink($id)),
            'pts' => $pts,
        ];
    }
    set_transient('unterwegs_map_data', $out, DAY_IN_SECONDS);
    return $out;
}

add_action('save_post', function ($post_id) {
    if (wp_is_post_revision($post_id) || wp_is_post_autosave($post_id)) return;
    delete_transient('unterwegs_map_data');
});
add_action('deleted_post', function () {
    delete_transient('unterwegs_map_data');
});

add_action('rest_api_init', function () {
    register_rest_route('unterwegs/v1', '/map', [
        'methods'             => 'GET',
        'permission_callback' => '__return_true',
        'callback'            => function () {
            $res = rest_ensure_response(unterwegs_map_data());
            // Browser/Proxy dürfen 10 Minuten zwischenspeichern – Startseite lädt schneller
            $res->header('Cache-Control', 'public, max-age=600');
            return $res;
        },
    ]);
});

add_action('wp_enqueue_scripts', function () {
    if (!is_front_page()) {
        return;
    }
    wp_enqueue_script('unterwegs-home-map', plugins_url('assets/home-map.js', __FILE__), [], UNTERWEGS_VERSION, true);
    wp_add_inline_script(
        'unterwegs-home-map',
        'window.UnterwegsMapUrl = ' . wp_json_encode(add_query_arg('rest_route', '/unterwegs/v1/map', home_url('/'))) . ';',
        'before'
    );
});

/* ------------------------------------------------------------------ *
 * 5. Galerien auf der ganzen Seite: nur EINE Lightbox
 *    Theme-Galerien (lightGallery, .js-popup-gallery-link) öffneten zusätzlich
 *    die Elementor-Lightbox – die beiden lagen übereinander.
 * ------------------------------------------------------------------ */
add_action('wp_footer', function () {
    ?>
    <script>
    (function () {
      function fix(root) {
        (root || document).querySelectorAll('.js-popup-gallery-link, .js-aheto-lg a, [data-uw-gallery] a').forEach(function (a) {
          a.setAttribute('data-elementor-open-lightbox', 'no');
        });
      }
      fix();
      document.addEventListener('DOMContentLoaded', function () { fix(); });
      // gebündelt (höchstens einmal pro Bild), damit Lazy-Load & Co. die Seite nicht ausbremsen
      var queued = false;
      new MutationObserver(function (list) {
        if (queued) return;
        for (var i = 0; i < list.length; i++) {
          if (list[i].addedNodes.length) {
            queued = true;
            requestAnimationFrame(function () { queued = false; fix(); });
            return;
          }
        }
      }).observe(document.documentElement, { childList: true, subtree: true });
    })();
    </script>
    <?php
}, 99);


/* ------------------------------------------------------------------ *
 * 6. Text aus der App reparieren (auch bei schon hochgeladenen Beiträgen)
 *    - Überschrift, in der versehentlich der ganze Absatz steckt → Überschrift + Absatz
 *    - **fett** → <strong>
 * ------------------------------------------------------------------ */
add_filter('the_content', function ($content) {
    if (strpos($content, 'unterwegs_kopf') === false && strpos($content, 'uw-head') === false) {
        return $content;
    }
    $content = preg_replace_callback(
        '#<h3([^>]*)>(.*?)</h3>#s',
        function ($m) {
            $inner = trim($m[2]);
            $parts = preg_split('#\s*(?:\r?\n|<br\s*/?>)\s*#', $inner, 2);
            if (count($parts) < 2 || trim($parts[1]) === '') {
                return '<h3' . $m[1] . '>' . str_replace('**', '', $inner) . '</h3>';
            }
            $rest = preg_replace('#\s*(?:\r?\n|<br\s*/?>)\s*#', '<br>', trim($parts[1]));
            return '<h3' . $m[1] . '>' . str_replace('**', '', $parts[0]) . '</h3>' . "\n<p>" . $rest . '</p>';
        },
        $content
    );
    $content = preg_replace('#\*\*(.+?)\*\*#s', '<strong>$1</strong>', $content);
    return $content;
}, 8);

/* ------------------------------------------------------------------ *
 * 7. Beitrags-Fuss für App-Beiträge: „Aktuellste“ + „Kategorien“
 *    Deine eigenen Beiträge haben diesen Block in Elementor; Beiträge aus
 *    der App bekommen ihn automatisch im gleichen Stil.
 * ------------------------------------------------------------------ */
function unterwegs_render_footer() {
    $recent = get_posts(['numberposts' => 3, 'post_status' => 'publish', 'suppress_filters' => false]);
    $h  = '<div class="uw-fuss"><div class="uw-fuss__col">';
    $h .= '<div class="widget widget_recent_posts--modern modern aheto_recent-posts"><h5 class="widget-recent-title uw-fuss__title">Aktuellste</h5><ul>';
    foreach ($recent as $p) {
        $img = get_the_post_thumbnail_url($p, 'thumbnail');
        $h .= '<li class="' . ($img ? 'with-thumb' : '') . '">';
        if ($img) $h .= '<div class="widget-img" style="background-image:url(' . esc_url($img) . ')"></div>';
        $h .= '<div class="widget-text"><a href="' . esc_url(get_permalink($p)) . '" class="post-title">'
            . esc_html(get_the_title($p)) . '</a><span class="post-date">'
            . esc_html(date_i18n('d F, Y', get_post_time('U', false, $p))) . '</span></div></li>';
    }
    $h .= '</ul></div></div><div class="uw-fuss__col">';
    $h .= '<h5 class="uw-fuss__title">Kategorien</h5><div class="tagcloud">';
    $cats = get_categories(['hide_empty' => true, 'orderby' => 'name']);
    foreach ($cats as $c) {
        $h .= '<a href="' . esc_url(get_category_link($c)) . '" class="tag-cloud-link">' . esc_html($c->name) . '</a> ';
    }
    $h .= '</div></div></div>';
    return $h;
}
add_shortcode('unterwegs_fuss', 'unterwegs_render_footer');

add_filter('the_content', function ($content) {
    if (!is_singular('post') || !in_the_loop() || !is_main_query()) return $content;
    // nur App-Beiträge (Kopf/Tour aus dem Plugin) und nur, wenn der Block nicht schon da ist
    if (strpos($content, 'uw-head') === false && strpos($content, 'uw-card') === false) return $content;
    if (strpos($content, 'uw-fuss') !== false || strpos($content, 'widget-recent-title') !== false) return $content;
    unterwegs_enqueue_style();
    return $content . unterwegs_render_footer();
}, 30);
