<?php
/**
 * Plugin Name: Yad Hormoz Mobile API
 * Description: Secure REST API foundation for the native Yad Hormoz mobile application.
 * Version: 0.1.0
 * Author: Yad Hormoz
 * Requires PHP: 7.4
 * Text Domain: yadhormoz-mobile-api
 */

if ( ! defined( 'ABSPATH' ) ) {
	exit;
}

final class YadHormoz_Mobile_API {
	const VERSION = '0.1.0';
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
			'/status',
			array(
				'methods'             => WP_REST_Server::READABLE,
				'callback'            => array( __CLASS__, 'status' ),
				'permission_callback' => '__return_true',
			)
		);
	}

	/**
	 * Public homepage data. Only published content is exposed.
	 * Values are read from the existing WordPress database.
	 */
	public static function home( WP_REST_Request $request ) {
		$per_page = min( 12, max( 1, (int) $request->get_param( 'per_page' ) ) );

		$memorials = self::public_posts( 'vcm_memorial', $per_page );
		$people    = post_type_exists( 'vcmmp_person' ) ? self::public_posts( 'vcmmp_person', 6 ) : array();

		$announcements = self::category_posts( 'announcement', $per_page );
		$advertisements = self::category_posts( 'advertisements', $per_page );

		$articles_query = new WP_Query(
			array(
				'post_type'           => 'post',
				'post_status'         => 'publish',
				'posts_per_page'      => $per_page,
				'ignore_sticky_posts' => true,
			)
		);

		$articles = array();
		foreach ( $articles_query->posts as $post ) {
			$articles[] = self::serialize_post( $post );
		}

		$hero = array(
			'title' => function_exists( 'yg_setting' ) ? yg_setting( 'yg_hero_title', 'یادشان همیشه جاودان' ) : 'یادشان همیشه جاودان',
			'text'  => function_exists( 'yg_setting' ) ? yg_setting( 'yg_hero_text', 'به یاد درگذشتگان عزیز؛ با احترام و مهر' ) : 'به یاد درگذشتگان عزیز؛ با احترام و مهر',
			'image' => '',
		);

		if ( function_exists( 'yg_setting' ) ) {
			$image_id = absint( yg_setting( 'yg_hero_image', 0 ) );
			if ( $image_id ) {
				$hero['image'] = (string) wp_get_attachment_image_url( $image_id, 'full' );
			}
		}

		return rest_ensure_response(
			array(
				'ok'            => true,
				'hero'          => $hero,
				'memorials'     => $memorials,
				'people'        => $people,
				'announcements' => $announcements,
				'advertisements'=> $advertisements,
				'articles'      => $articles,
			)
		);
	}

	private static function public_posts( $post_type, $limit ) {
		$query = new WP_Query(
			array(
				'post_type'           => $post_type,
				'post_status'         => 'publish',
				'posts_per_page'      => $limit,
				'orderby'             => 'date',
				'order'               => 'DESC',
				'ignore_sticky_posts' => true,
			)
		);

		$items = array();
		foreach ( $query->posts as $post ) {
			$items[] = self::serialize_post( $post );
		}
		return $items;
	}

	private static function category_posts( $slug, $limit ) {
		$category = get_category_by_slug( $slug );
		if ( ! $category ) {
			return array();
		}

		$query = new WP_Query(
			array(
				'post_type'           => 'post',
				'post_status'         => 'publish',
				'posts_per_page'      => $limit,
				'cat'                 => (int) $category->term_id,
				'orderby'             => 'date',
				'order'               => 'DESC',
				'ignore_sticky_posts' => true,
			)
		);

		$items = array();
		foreach ( $query->posts as $post ) {
			$items[] = self::serialize_post( $post );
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
			'id'        => (int) $post->ID,
			'title'     => get_the_title( $post ),
			'url'       => get_permalink( $post ),
			'excerpt'   => wp_trim_words( wp_strip_all_tags( get_the_excerpt( $post ) ), 32 ),
			'image'     => $image ? $image : '',
			'date'      => get_post_time( DATE_W3C, true, $post ),
			'post_type' => $post->post_type,
		);
	}

	public static function status( WP_REST_Request $request ) {
		return rest_ensure_response(
			array(
				'ok'      => true,
				'service' => 'yadhormoz-mobile-api',
				'version' => self::VERSION,
				'site'    => get_bloginfo( 'name' ),
			)
		);
	}
}

YadHormoz_Mobile_API::init();
