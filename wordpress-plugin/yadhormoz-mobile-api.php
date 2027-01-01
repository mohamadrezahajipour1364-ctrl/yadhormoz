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
			'/status',
			array(
				'methods'             => WP_REST_Server::READABLE,
				'callback'            => array( __CLASS__, 'status' ),
				'permission_callback' => '__return_true',
			)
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
