<?php
/**
 * Plugin Name: Yad Hormoz Mobile API
 * Description: REST API bridge for the native Yad Hormoz app, using the existing WordPress data and theme settings.
 * Version: 0.2.0
 * Author: Yad Hormoz
 * Requires PHP: 7.4
 * Text Domain: yadhormoz-mobile-api
 */

if ( ! defined( 'ABSPATH' ) ) {
	exit;
}

final class YadHormoz_Mobile_API {
	const VERSION = '0.2.0';
	const REST_NAMESPACE = 'yadhormoz-mobile/v1';

	public static function init() {
		add_action( 'rest_api_init', array( __CLASS__, 'register_routes' ) );
	}

	public static function register_routes() {
		register_rest_route(
			self::REST_NAMESPACE,
			'/home',
			array(
				'methods'             => WP_REST_Server::READABLE,
				'callback'            => array( __CLASS__, 'home' ),
				'permission_callback' => '__return_true',
				'args'                => array(
					'per_page' => array( 'default' => 6, 'sanitize_callback' => 'absint' ),
				),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/search',
			array(
				'methods'             => WP_REST_Server::READABLE,
				'callback'            => array( __CLASS__, 'search' ),
				'permission_callback' => '__return_true',
				'args'                => array(
					'first'  => array( 'default' => '', 'sanitize_callback' => 'sanitize_text_field' ),
					'last'   => array( 'default' => '', 'sanitize_callback' => 'sanitize_text_field' ),
					'father' => array( 'default' => '', 'sanitize_callback' => 'sanitize_text_field' ),
					'mother' => array( 'default' => '', 'sanitize_callback' => 'sanitize_text_field' ),
				),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/status',
			array(
				'methods'             => WP_REST_Server::READABLE,
				'callback'            => array( __CLASS__, 'status' ),
				'permission_callback' => '__return_true',
			)
		);
	}

	/** Read public homepage content and the same display settings used by the theme. */
	public static function home( WP_REST_Request $request ) {
		$per_page = min( 24, max( 1, (int) $request->get_param( 'per_page' ) ) );

		$memorial_limit = self::theme_number( 'yg_memorial_count', $per_page );
		$announcement_limit = self::theme_number( 'yg_announcement_count', $per_page );
		$advertisement_limit = self::theme_number( 'yg_ad_count', $per_page );
		$article_limit = self::theme_number( 'yg_article_count', $per_page );

		$hero_image = '';
		if ( function_exists( 'yg_setting' ) ) {
			$image_id = absint( yg_setting( 'yg_hero_image', 0 ) );
			if ( $image_id ) {
				$hero_image = (string) wp_get_attachment_image_url( $image_id, 'full' );
			}
		}

		$category = get_category_by_slug( 'advertisements' );
		if ( ! $category ) {
			$category = get_category_by_slug( 'tablighat' );
		}

		$articles = self::category_posts( 'uncategorized', 0 ); // Replaced below with the normal latest-post query.
		$articles_query = new WP_Query(
			array(
				'post_type'           => 'post',
				'post_status'         => 'publish',
				'posts_per_page'      => $article_limit,
				'ignore_sticky_posts' => true,
			)
		);
		$articles = self::serialize_posts( $articles_query->posts );

		$settings = array(
			'show_hero'          => self::theme_flag( 'yg_show_hero', true ),
			'show_memorials'     => self::theme_flag( 'yg_show_memorials', true ),
			'show_announcements' => self::theme_flag( 'yg_show_announcements', true ),
			'show_advertisements'=> self::theme_flag( 'yg_show_ad', true ),
			'show_articles'      => self::theme_flag( 'yg_show_articles', true ),
		);

		return rest_ensure_response(
			array(
				'ok'       => true,
				'settings' => $settings,
				'hero'     => array(
					'title' => self::theme_value( 'yg_hero_title', 'یادشان همیشه جاودان' ),
					'text'  => self::theme_value( 'yg_hero_text', 'به یاد درگذشتگان عزیز؛ با احترام و مهر' ),
					'image' => $hero_image,
				),
				'headings' => array(
					'memorials'     => self::theme_value( 'yg_memorial_heading', 'جدیدترین متوفیان ثبت شده' ),
					'people'        => 'چهره‌های ماندگار رامهرمز',
					'announcements' => self::theme_value( 'yg_announcement_heading', 'جدیدترین اعلامیه‌ها' ),
					'advertisements'=> self::theme_value( 'yg_ad_heading', 'تبلیغات' ),
					'articles'      => self::theme_value( 'yg_article_heading', 'جدیدترین مقالات' ),
				),
				'memorials' => self::public_posts( 'vcm_memorial', $memorial_limit ),
				'people' => post_type_exists( 'vcmmp_person' ) ? self::public_posts( 'vcmmp_person', 6 ) : array(),
				'announcements' => self::category_posts( 'announcement', $announcement_limit ),
				'advertisements' => $category ? self::category_posts( (string) $category->slug, $advertisement_limit ) : array(),
				'articles' => $articles,
				'links' => array(
					'people' => home_url( '/chehreha/' ),
					'member_panel' => self::portal_url(),
					'contact_phone' => self::theme_value( 'yg_footer_phone', '' ),
				),
			)
		);
	}

	/** Uses the exact matching routine already used by the WordPress theme when available. */
	public static function search( WP_REST_Request $request ) {
		$values = array(
			'first'  => sanitize_text_field( (string) $request->get_param( 'first' ) ),
			'last'   => sanitize_text_field( (string) $request->get_param( 'last' ) ),
			'father' => sanitize_text_field( (string) $request->get_param( 'father' ) ),
			'mother' => sanitize_text_field( (string) $request->get_param( 'mother' ) ),
		);
		$has_criteria = (bool) array_filter( $values, static function ( $value ) {
			return '' !== trim( $value );
		} );

		if ( ! $has_criteria ) {
			return new WP_Error( 'search_criteria_required', 'لطفاً حداقل یکی از مشخصات را وارد کنید.', array( 'status' => 400 ) );
		}

		if ( function_exists( 'yg_find_memorial_matches' ) ) {
			$matches = yg_find_memorial_matches( $values );
			$memorials = self::posts_from_ids( $matches['memorials'] ?? array() );
			$people = self::posts_from_ids( $matches['people'] ?? array() );
		} else {
			$memorials = self::fallback_title_search( 'vcm_memorial', $values );
			$people = post_type_exists( 'vcmmp_person' ) ? self::fallback_title_search( 'vcmmp_person', $values ) : array();
		}

		return rest_ensure_response(
			array(
				'ok' => true,
				'memorials' => $memorials,
				'people' => $people,
				'count' => count( $memorials ) + count( $people ),
			)
		);
	}

	private static function fallback_title_search( $post_type, $values ) {
		$search = trim( $values['first'] . ' ' . $values['last'] );
		if ( '' === $search ) {
			return array();
		}
		$query = new WP_Query(
			array(
				'post_type' => $post_type,
				'post_status' => 'publish',
				'posts_per_page' => 50,
				's' => $search,
				'orderby' => 'date',
				'order' => 'DESC',
			)
		);
		return self::serialize_posts( $query->posts );
	}

	private static function posts_from_ids( $ids ) {
		$items = array();
		foreach ( (array) $ids as $id ) {
			$post = get_post( absint( $id ) );
			if ( $post && 'publish' === $post->post_status ) {
				$items[] = self::serialize_post( $post );
			}
		}
		return $items;
	}

	private static function public_posts( $post_type, $limit ) {
		$query = new WP_Query(
			array(
				'post_type' => $post_type,
				'post_status' => 'publish',
				'posts_per_page' => $limit,
				'orderby' => 'date',
				'order' => 'DESC',
				'ignore_sticky_posts' => true,
			)
		);
		return self::serialize_posts( $query->posts );
	}

	private static function category_posts( $slug, $limit ) {
		$category = get_category_by_slug( $slug );
		if ( ! $category ) {
			return array();
		}
		$query = new WP_Query(
			array(
				'post_type' => 'post',
				'post_status' => 'publish',
				'posts_per_page' => $limit,
				'cat' => (int) $category->term_id,
				'orderby' => 'date',
				'order' => 'DESC',
				'ignore_sticky_posts' => true,
			)
		);
		return self::serialize_posts( $query->posts );
	}

	private static function serialize_posts( $posts ) {
		$items = array();
		foreach ( $posts as $post ) {
			$item = self::serialize_post( $post );
			if ( ! empty( $item ) ) {
				$items[] = $item;
			}
		}
		return $items;
	}

	private static function serialize_post( $post ) {
		$post = get_post( $post );
		if ( ! $post || 'publish' !== $post->post_status ) {
			return array();
		}
		$image = get_the_post_thumbnail_url( $post, 'medium_large' );
		return array(
			'id' => (int) $post->ID,
			'title' => get_the_title( $post ),
			'url' => get_permalink( $post ),
			'excerpt' => wp_trim_words( wp_strip_all_tags( get_the_excerpt( $post ) ), 32 ),
			'image' => $image ? $image : '',
			'date' => get_post_time( DATE_W3C, true, $post ),
			'post_type' => $post->post_type,
		);
	}

	private static function theme_value( $key, $default = '' ) {
		return function_exists( 'yg_setting' ) ? yg_setting( $key, $default ) : $default;
	}

	private static function theme_flag( $key, $default ) {
		return (bool) absint( self::theme_value( $key, $default ? 1 : 0 ) );
	}

	private static function theme_number( $key, $fallback ) {
		$value = absint( self::theme_value( $key, $fallback ) );
		return min( 24, max( 1, $value ? $value : $fallback ) );
	}

	private static function portal_url() {
		$page_id = (int) get_option( 'vcm_portal_page_id', 0 );
		return $page_id ? get_permalink( $page_id ) : wp_login_url( home_url( '/' ) );
	}

	public static function status( WP_REST_Request $request ) {
		return rest_ensure_response(
			array(
				'ok' => true,
				'service' => 'yadhormoz-mobile-api',
				'version' => self::VERSION,
				'site' => get_bloginfo( 'name' ),
			)
		);
	}
}

YadHormoz_Mobile_API::init();
