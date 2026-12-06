<?php
/**
 * Plugin Name: Unterwegs – Touren
 * Description: Zeigt Touren aus der Unterwegs-App an: Karte (swisstopo), Höhenprofil, Tour-Steckbrief, Fotos und GPX-Download. Trägt alle Touren automatisch in die Karte auf der Startseite ein. Shortcode: [unterwegs_tour]
 * Version: 1.4.0
 * Author: howeverto.me
 * License: GPLv2 or later
 * Text Domain: unterwegs-touren
 */

if (!defined('ABSPATH')) {
    exit;
}

define('UNTERWEGS_VERSION', '1.4.0');

/* ------------------------------------------------------------------ *
 * 1. Felder, die die App über die REST-API befüllt
 * ------------------------------------------------------------------ */
add_action('init', function () {
    $fields = ['unterwegs_track', 'unterwegs_stats', 'unterwegs_photos', 'unterwegs_difficulty', 'unterwegs_type'];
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

    ob_start();
    ?>
    <div class="unterwegs-tour">
        <?php if ($items) : ?>
            <dl class="unterwegs-stats">
                <?php foreach ($items as $label => $value) : ?>
                    <div><dt><?php echo esc_html($label); ?></dt><dd><?php echo esc_html($value); ?></dd></div>
                <?php endforeach; ?>
            </dl>
        <?php endif; ?>
        <?php if ($has_track) : ?>
        <div id="<?php echo esc_attr($map_id); ?>" class="unterwegs-map"></div>
        <script type="application/json" class="unterwegs-data" data-map="<?php echo esc_attr($map_id); ?>">
            <?php echo wp_json_encode($map_data, JSON_HEX_TAG | JSON_HEX_AMP | JSON_UNESCAPED_SLASHES); ?>
        </script>
        <?php echo unterwegs_profile_svg($track); // SVG ist intern erzeugt ?>
        <p class="unterwegs-gpx">
            <a href="<?php echo esc_url($gpx_url); ?>" download>⬇ GPX-Datei herunterladen</a>
        </p>
        <?php endif; ?>
    </div>
    <?php
    return ob_get_clean();
}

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
    $w = 800; $h = 200; $left = 50; $bottom = 24; $top = 10;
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
        $out[] = [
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

add_action('save_post', function () {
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
            return rest_ensure_response(unterwegs_map_data());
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
