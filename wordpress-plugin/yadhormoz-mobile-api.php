<?php
/**
 * Plugin Name: Yad Hormoz Mobile API
 * Description: REST API bridge for the native Yad Hormoz app, using the existing WordPress data and theme settings.
 * Version: 0.7.0
 * Author: Yad Hormoz
 * Requires PHP: 7.4
 * Text Domain: yadhormoz-mobile-api
 */

if ( ! defined( 'ABSPATH' ) ) {
	exit;
}

final class YadHormoz_Mobile_API {
	const VERSION = '0.7.0';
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
			'/archive',
			array(
				'methods' => WP_REST_Server::READABLE,
				'callback' => array( __CLASS__, 'public_archive' ),
				'permission_callback' => '__return_true',
				'args' => array(
					'section' => array( 'required' => true, 'sanitize_callback' => 'sanitize_key' ),
					'page' => array( 'default' => 1, 'sanitize_callback' => 'absint' ),
					'per_page' => array( 'default' => 20, 'sanitize_callback' => 'absint' ),
				),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/content/(?P<id>\\d+)',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'content_detail' ), 'permission_callback' => '__return_true', 'args' => array( 'id' => array( 'sanitize_callback' => 'absint' ) ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/memorial/(?P<id>\\d+)',
			array(
				'methods' => WP_REST_Server::READABLE,
				'callback' => array( __CLASS__, 'memorial_detail' ),
				'permission_callback' => '__return_true',
				'args' => array( 'id' => array( 'sanitize_callback' => 'absint' ) ),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/memorial/(?P<id>\\d+)/fatiha',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'add_fatiha' ), 'permission_callback' => '__return_true' )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/memorial/(?P<id>\\d+)/notes',
			array(
				array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'public_memorial_notes' ), 'permission_callback' => '__return_true' ),
				array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'create_public_memorial_note' ), 'permission_callback' => '__return_true' ),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/people/form',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'people_form' ), 'permission_callback' => '__return_true' )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/people',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'submit_person' ), 'permission_callback' => '__return_true' )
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
			'/auth/register',
			array(
				'methods' => WP_REST_Server::CREATABLE,
				'callback' => array( __CLASS__, 'register_member' ),
				'permission_callback' => '__return_true',
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/auth/login',
			array(
				'methods' => WP_REST_Server::CREATABLE,
				'callback' => array( __CLASS__, 'login_member' ),
				'permission_callback' => '__return_true',
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/auth/me',
			array(
				'methods' => WP_REST_Server::READABLE,
				'callback' => array( __CLASS__, 'current_member' ),
				'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/password',
			array(
				'methods' => WP_REST_Server::CREATABLE,
				'callback' => array( __CLASS__, 'change_member_password' ),
				'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/profile',
			array(
				'methods' => WP_REST_Server::CREATABLE,
				'callback' => array( __CLASS__, 'update_member_profile' ),
				'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/memorial-form',
			array(
				'methods' => WP_REST_Server::READABLE,
				'callback' => array( __CLASS__, 'member_memorial_form' ),
				'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/memorials',
			array(
				array(
					'methods' => WP_REST_Server::READABLE,
					'callback' => array( __CLASS__, 'member_memorials' ),
					'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
				),
				array(
					'methods' => WP_REST_Server::CREATABLE,
					'callback' => array( __CLASS__, 'save_member_memorial' ),
					'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
				),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/memorials/(?P<id>\\d+)',
			array(
				array(
					'methods' => WP_REST_Server::READABLE,
					'callback' => array( __CLASS__, 'member_memorial_detail' ),
					'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
					'args' => array( 'id' => array( 'sanitize_callback' => 'absint' ) ),
				),
				array(
					'methods' => WP_REST_Server::DELETABLE,
					'callback' => array( __CLASS__, 'delete_member_memorial' ),
					'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
					'args' => array( 'id' => array( 'sanitize_callback' => 'absint' ) ),
				),
				array(
					'methods' => 'PUT',
					'callback' => array( __CLASS__, 'save_member_memorial' ),
					'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
					'args' => array( 'id' => array( 'sanitize_callback' => 'absint' ) ),
				),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/memorials/(?P<id>\\d+)/images',
			array(
				'methods' => WP_REST_Server::CREATABLE,
				'callback' => array( __CLASS__, 'upload_memorial_images' ),
				'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
				'args' => array( 'id' => array( 'sanitize_callback' => 'absint' ) ),
			)
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/notes/(?P<id>\\d+)/reply',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'reply_member_note' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/notes/(?P<id>\\d+)',
			array( 'methods' => WP_REST_Server::DELETABLE, 'callback' => array( __CLASS__, 'delete_member_note' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/collaboration-requests',
			array(
				array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_collaboration_requests' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
				array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'create_member_collaboration_request' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/collaboration-requests/(?P<id>\\d+)/review',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'review_member_collaboration_request' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/family-memorials',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'family_manageable_memorials' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/family-relations',
			array(
				array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'family_relations' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
				array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'add_family_relation' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/family-relations/(?P<id>\\d+)',
			array( 'methods' => WP_REST_Server::DELETABLE, 'callback' => array( __CLASS__, 'delete_family_relation' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/family-preview',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'preview_family_relation' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/family-search',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'search_family_memorials' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/people',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_people_submissions' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/announcements/form',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_announcements_form' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/announcements',
			array(
				array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_announcements' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
				array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'create_member_announcement' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/announcements/(?P<id>\\d+)/tracking',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'track_member_announcement' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/ads/form',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_ads_form' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/ads',
			array(
				array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_ads' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
				array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'create_member_ad' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/ads/(?P<id>\\d+)/tracking',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'track_member_ad_payment' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/ads/(?P<id>\\d+)/renew',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'renew_member_ad' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/ticket-form',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_ticket_form' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/tickets',
			array(
				array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_tickets' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
				array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'create_member_ticket' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) ),
			)
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/tickets/(?P<id>\\d+)',
			array( 'methods' => WP_REST_Server::READABLE, 'callback' => array( __CLASS__, 'member_ticket_detail' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/tickets/(?P<id>\\d+)/reply',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'reply_member_ticket' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);
		register_rest_route(
			self::REST_NAMESPACE,
			'/member/tickets/(?P<id>\\d+)/toggle',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'toggle_member_ticket' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/memorials/(?P<id>\\d+)/checkout',
			array( 'methods' => WP_REST_Server::CREATABLE, 'callback' => array( __CLASS__, 'resume_memorial_checkout' ), 'permission_callback' => array( __CLASS__, 'require_mobile_token' ) )
		);

		register_rest_route(
			self::REST_NAMESPACE,
			'/member/memorials/(?P<id>\\d+)/transfer',
			array(
				'methods' => WP_REST_Server::CREATABLE,
				'callback' => array( __CLASS__, 'submit_member_transfer' ),
				'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
				'args' => array( 'id' => array( 'sanitize_callback' => 'absint' ) ),
			)
		);


		register_rest_route(
			self::REST_NAMESPACE,
			'/auth/logout',
			array(
				'methods' => WP_REST_Server::CREATABLE,
				'callback' => array( __CLASS__, 'logout_member' ),
				'permission_callback' => array( __CLASS__, 'require_mobile_token' ),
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


	/** Create a member using the same required fields and role as the VCM portal. */
	public static function register_member( WP_REST_Request $request ) {
		$name = sanitize_text_field( (string) $request->get_param( 'display_name' ) );
		$phone = (string) $request->get_param( 'phone' );
		$phone = strtr( $phone, array( '۰'=>'0','۱'=>'1','۲'=>'2','۳'=>'3','۴'=>'4','۵'=>'5','۶'=>'6','۷'=>'7','۸'=>'8','۹'=>'9','٠'=>'0','١'=>'1','٢'=>'2','٣'=>'3','٤'=>'4','٥'=>'5','٦'=>'6','٧'=>'7','٨'=>'8','٩'=>'9' ) );
		$phone = preg_replace( '/[^0-9]/', '', $phone );
		$username = sanitize_user( (string) $request->get_param( 'username' ), true );
		$password = (string) $request->get_param( 'password' );
		if ( ! $name || ! $phone || ! $username || strlen( $password ) < 8 ) {
			return new WP_Error( 'invalid_registration', 'نام، شماره موبایل، نام کاربری و رمز عبور حداقل ۸ نویسه‌ای لازم است.', array( 'status' => 400 ) );
		}
		if ( ! preg_match( '/^09[0-9]{9}$/', $phone ) ) {
			return new WP_Error( 'invalid_phone', 'شماره موبایل باید ۱۱ رقم و با ۰۹ شروع شود.', array( 'status' => 400 ) );
		}
		if ( username_exists( $username ) ) {
			return new WP_Error( 'account_exists', 'این نام کاربری قبلاً ثبت شده است.', array( 'status' => 409 ) );
		}
		$existing_phone = get_users( array( 'meta_key' => 'vcm_phone', 'meta_value' => $phone, 'number' => 1, 'fields' => 'ids' ) );
		if ( ! empty( $existing_phone ) ) {
			return new WP_Error( 'phone_exists', 'این شماره موبایل قبلاً در سامانه ثبت شده است.', array( 'status' => 409 ) );
		}
		if ( ! get_role( 'vcm_member' ) ) {
			return new WP_Error( 'member_role_missing', 'نقش عضو در افزونه مدیریت آرامستان فعال نیست.', array( 'status' => 503 ) );
		}
		$name_parts = preg_split( '/\\s+/u', trim( $name ), 2 );
		$user_id = wp_insert_user( array(
			'user_login' => $username, 'user_pass' => $password, 'user_email' => '',
			'display_name' => $name, 'first_name' => $name_parts[0] ?? '',
			'last_name' => $name_parts[1] ?? '', 'nickname' => $name, 'role' => 'vcm_member',
		) );
		if ( is_wp_error( $user_id ) ) {
			return new WP_Error( 'registration_failed', 'ثبت‌نام انجام نشد. دوباره تلاش کنید.', array( 'status' => 500 ) );
		}
		update_user_meta( $user_id, 'vcm_phone', $phone );
		$user = get_user_by( 'id', $user_id );
		return new WP_REST_Response( array( 'ok' => true, 'token' => self::issue_mobile_token( $user_id ), 'user' => self::member_payload( $user ) ), 201 );
	}

	/** Authenticate against WordPress credentials; rate-limit repeated failures. */
	public static function login_member( WP_REST_Request $request ) {
		$login = sanitize_text_field( (string) $request->get_param( 'login' ) );
		$password = (string) $request->get_param( 'password' );
		if ( '' === $login || '' === $password ) {
			return new WP_Error( 'credentials_required', 'نام کاربری و رمز عبور را وارد کنید.', array( 'status' => 400 ) );
		}

		$ip = isset( $_SERVER['REMOTE_ADDR'] ) ? sanitize_text_field( wp_unslash( $_SERVER['REMOTE_ADDR'] ) ) : 'unknown';
		$rate_key = 'yhm_login_' . md5( strtolower( $login ) . '|' . $ip );
		$attempts = (int) get_transient( $rate_key );
		if ( $attempts >= 8 ) {
			return new WP_Error( 'too_many_attempts', 'تعداد تلاش‌ها زیاد است. چند دقیقه دیگر دوباره امتحان کنید.', array( 'status' => 429 ) );
		}

		$normalized_phone = strtr( $login, array( '۰'=>'0','۱'=>'1','۲'=>'2','۳'=>'3','۴'=>'4','۵'=>'5','۶'=>'6','۷'=>'7','۸'=>'8','۹'=>'9','٠'=>'0','١'=>'1','٢'=>'2','٣'=>'3','٤'=>'4','٥'=>'5','٦'=>'6','٧'=>'7','٨'=>'8','٩'=>'9' ) );
		$normalized_phone = preg_replace( '/[^0-9]/', '', $normalized_phone );
		$user = is_email( $login ) ? get_user_by( 'email', $login ) : get_user_by( 'login', $login );
		if ( preg_match( '/^09[0-9]{9}$/', $normalized_phone ) ) {
			$phone_users = get_users( array( 'meta_key' => 'vcm_phone', 'meta_value' => $normalized_phone, 'number' => 1, 'fields' => 'all' ) );
			if ( ! empty( $phone_users ) ) { $user = $phone_users[0]; }
		}
		$creds = array(
			'user_login' => $user ? $user->user_login : $login,
			'user_password' => $password,
			'remember' => false,
		);
		$authenticated = wp_authenticate( $creds['user_login'], $creds['user_password'] );
		if ( is_wp_error( $authenticated ) ) {
			set_transient( $rate_key, $attempts + 1, 15 * MINUTE_IN_SECONDS );
			return new WP_Error( 'invalid_credentials', 'نام کاربری یا رمز عبور صحیح نیست.', array( 'status' => 401 ) );
		}
		delete_transient( $rate_key );
		$token = self::issue_mobile_token( $authenticated->ID );
		return rest_ensure_response( array(
			'ok' => true,
			'token' => $token,
			'user' => self::member_payload( $authenticated ),
		) );
	}

	/** Validate a revocable, expiring bearer token without exposing WordPress cookies. */
	public static function require_mobile_token( $request ) {
		$header = (string) $request->get_header( 'authorization' );
		if ( ! preg_match( '/^Bearer\s+([A-Za-z0-9._-]+)$/', $header, $matches ) ) {
			return new WP_Error( 'authentication_required', 'برای ادامه وارد حساب کاربری شوید.', array( 'status' => 401 ) );
		}
		$token = $matches[1];
		$user_id = self::validate_mobile_token( $token );
		if ( ! $user_id ) {
			return new WP_Error( 'invalid_token', 'نشست ورود معتبر نیست؛ دوباره وارد شوید.', array( 'status' => 401 ) );
		}
		wp_set_current_user( $user_id );
		return true;
	}

	private static function issue_mobile_token( $user_id ) {
		$token = bin2hex( random_bytes( 32 ) );
		update_user_meta( $user_id, '_yhm_mobile_token_hash', hash( 'sha256', $token ) );
		update_user_meta( $user_id, '_yhm_mobile_token_expires', time() + ( 30 * DAY_IN_SECONDS ) );
		return $token;
	}

	private static function validate_mobile_token( $token ) {
		$users = get_users( array(
			'meta_key' => '_yhm_mobile_token_hash',
			'meta_value' => hash( 'sha256', $token ),
			'number' => 1,
			'fields' => 'ID',
		) );
		if ( empty( $users ) ) {
			return 0;
		}
		$user_id = (int) $users[0];
		$expires = (int) get_user_meta( $user_id, '_yhm_mobile_token_expires', true );
		if ( $expires < time() ) {
			delete_user_meta( $user_id, '_yhm_mobile_token_hash' );
			delete_user_meta( $user_id, '_yhm_mobile_token_expires' );
			return 0;
		}
		return $user_id;
	}

	/** Expose the exact configured member form schema and payment mode. */
	public static function member_memorial_form( WP_REST_Request $request ) {
		if ( ! in_array( 'vcm_member', (array) wp_get_current_user()->roles, true ) ) {
			return new WP_Error( 'member_only', 'این بخش فقط برای اعضای آرامستان مجاز است.', array( 'status' => 403 ) );
		}
		$settings = wp_parse_args( get_option( 'vcmmp_settings', array() ), array( 'fee_mode' => 'free', 'fee_amount' => 0, 'image_package_fee' => 200000, 'payment_card_enabled' => 0, 'payment_card' => '', 'payment_owner' => '', 'memorial_titles' => array(), 'fields' => array() ) );
		$fields = array();
		foreach ( (array) $settings['fields'] as $field ) {
			if ( ! is_array( $field ) ) { continue; }
			$key = sanitize_key( $field['key'] ?? '' );
			$label = sanitize_text_field( $field['label'] ?? '' );
			$type = in_array( $field['type'] ?? 'text', array( 'text', 'date', 'textarea', 'number' ), true ) ? $field['type'] : 'text';
			if ( '' !== $key && '' !== $label && ! in_array( $key, array( 'full_name', 'portrait', 'owner' ), true ) ) {
				$fields[] = array( 'key' => $key, 'label' => $label, 'type' => $type, 'required' => ! empty( $field['required'] ) );
			}
		}
		return rest_ensure_response( array(
			'ok' => true,
			'fee_mode' => ( 'paid' === ( $settings['fee_mode'] ?? 'free' ) ) ? 'paid' : 'free',
			'fee_amount' => absint( $settings['fee_amount'] ?? 0 ),
			'image_package_fee' => absint( $settings['image_package_fee'] ?? 200000 ),
			'card_payment_enabled' => ! empty( $settings['payment_card_enabled'] ) && ! empty( $settings['payment_card'] ),
			'online_payment_enabled' => ! empty( $settings['payment_online_enabled'] ) && class_exists( 'WooCommerce' ),
			'payment_card' => (string) ( $settings['payment_card'] ?? '' ),
			'payment_owner' => (string) ( $settings['payment_owner'] ?? '' ),
			'memorial_titles' => array_values( array_map( 'sanitize_text_field', (array) $settings['memorial_titles'] ) ),
			'fields' => $fields,
		) );
	}

	public static function add_fatiha( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		if ( ! $id || ! in_array( get_post_type( $id ), array( 'vcm_memorial', 'vcmmp_person' ), true ) || 'publish' !== get_post_status( $id ) ) {
			return new WP_Error( 'memorial_not_found', 'صفحه یادبود پیدا نشد.', array( 'status' => 404 ) );
		}
		$settings = get_option( 'vcmmp_settings', array() );
		if ( isset( $settings['fatiha'] ) && ! $settings['fatiha'] ) {
			return new WP_Error( 'fatiha_disabled', 'امکان ثبت فاتحه برای این صفحه فعال نیست.', array( 'status' => 403 ) );
		}
		$ip = isset( $_SERVER['REMOTE_ADDR'] ) ? sanitize_text_field( wp_unslash( $_SERVER['REMOTE_ADDR'] ) ) : 'unknown';
		$key = 'yhm_fatiha_' . md5( $ip . '|' . $id );
		if ( get_transient( $key ) ) {
			return new WP_Error( 'fatiha_rate_limited', 'فاتحه شما قبلاً ثبت شده است؛ کمی بعد دوباره تلاش کنید.', array( 'status' => 429 ) );
		}
		set_transient( $key, 1, MINUTE_IN_SECONDS );
		$count = absint( get_post_meta( $id, '_vcmmp_fatiha_count', true ) ) + 1;
		update_post_meta( $id, '_vcmmp_fatiha_count', $count );
		return rest_ensure_response( array( 'ok' => true, 'count' => $count, 'message' => 'فاتحه شما ثبت شد؛ سپاسگزاریم.' ) );
	}

	public static function public_memorial_notes( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		if ( ! $id || ! in_array( get_post_type( $id ), array( 'vcm_memorial', 'vcmmp_person' ), true ) || 'publish' !== get_post_status( $id ) ) {
			return new WP_Error( 'memorial_not_found', 'صفحه یادبود پیدا نشد.', array( 'status' => 404 ) );
		}
		$settings = get_option( 'vcmmp_settings', array() );
		if ( isset( $settings['notes'] ) && ! $settings['notes'] ) { return rest_ensure_response( array( 'ok' => true, 'items' => array() ) ); }
		$posts = get_posts( array( 'post_type' => 'vcm_memorial_note', 'post_status' => 'publish', 'posts_per_page' => 30, 'meta_key' => '_vcmmp_memorial_id', 'meta_value' => $id, 'orderby' => 'date', 'order' => 'DESC' ) );
		$items = array();
		foreach ( $posts as $note ) {
			$items[] = array( 'id' => (int) $note->ID, 'name' => get_the_title( $note ), 'body' => $note->post_content, 'relation' => (string) get_post_meta( $note->ID, '_vcmmp_relation', true ), 'reply' => (string) get_post_meta( $note->ID, '_vcmmp_owner_reply', true ), 'date' => get_post_time( DATE_W3C, true, $note ) );
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $items ) );
	}

	public static function create_public_memorial_note( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		if ( ! $id || ! in_array( get_post_type( $id ), array( 'vcm_memorial', 'vcmmp_person' ), true ) || 'publish' !== get_post_status( $id ) ) {
			return new WP_Error( 'memorial_not_found', 'صفحه یادبود پیدا نشد.', array( 'status' => 404 ) );
		}
		$settings = get_option( 'vcmmp_settings', array() );
		if ( isset( $settings['notes'] ) && ! $settings['notes'] ) { return new WP_Error( 'notes_disabled', 'ثبت دل‌نوشته برای این صفحه فعال نیست.', array( 'status' => 403 ) ); }
		$name = is_user_logged_in() ? ( wp_get_current_user()->display_name ?: wp_get_current_user()->user_login ) : sanitize_text_field( (string) $request->get_param( 'name' ) );
		$body = sanitize_textarea_field( (string) $request->get_param( 'body' ) );
		$relation = sanitize_text_field( (string) $request->get_param( 'relation' ) );
		if ( '' === $name || '' === $body ) { return new WP_Error( 'note_required', 'نام و متن دل‌نوشته الزامی است.', array( 'status' => 400 ) ); }
		if ( ( function_exists( 'mb_strlen' ) ? mb_strlen( $name, 'UTF-8' ) : strlen( $name ) ) > 100 || ( function_exists( 'mb_strlen' ) ? mb_strlen( $relation, 'UTF-8' ) : strlen( $relation ) ) > 100 || ( function_exists( 'mb_strlen' ) ? mb_strlen( $body, 'UTF-8' ) : strlen( $body ) ) > 3000 ) {
			return new WP_Error( 'note_too_long', 'طول یکی از فیلدها بیش از حد مجاز است.', array( 'status' => 422 ) );
		}
		$ip = isset( $_SERVER['REMOTE_ADDR'] ) ? sanitize_text_field( wp_unslash( $_SERVER['REMOTE_ADDR'] ) ) : 'unknown';
		$key = 'yhm_note_' . md5( $ip . '|' . $id );
		if ( get_transient( $key ) ) { return new WP_Error( 'note_rate_limited', 'لطفاً پیش از ثبت دل‌نوشته بعدی کمی صبر کنید.', array( 'status' => 429 ) ); }
		set_transient( $key, 1, 2 * MINUTE_IN_SECONDS );
		$note_id = wp_insert_post( array( 'post_type' => 'vcm_memorial_note', 'post_status' => 'publish', 'post_title' => $name, 'post_content' => $body, 'post_author' => get_current_user_id() ), true );
		if ( is_wp_error( $note_id ) ) { return new WP_Error( 'note_save_failed', 'ثبت دل‌نوشته انجام نشد.', array( 'status' => 500 ) ); }
		update_post_meta( $note_id, '_vcmmp_memorial_id', $id );
		update_post_meta( $note_id, '_vcmmp_relation', $relation );
		return new WP_REST_Response( array( 'ok' => true, 'message' => 'دل‌نوشته شما ثبت شد.' ), 201 );
	}

	/** Check whether a member owns or collaborates on a memorial. */
	private static function member_can_manage_memorial( $memorial_id, $user_id ) {
		$post = get_post( absint( $memorial_id ) );
		if ( ! $post || 'vcm_memorial' !== $post->post_type ) { return false; }
		if ( (int) $post->post_author === (int) $user_id || user_can( $user_id, 'manage_options' ) ) { return true; }
		$collabs = get_post_meta( $memorial_id, '_vcmmp_collaborators', true );
		return is_array( $collabs ) && in_array( (int) $user_id, array_map( 'intval', $collabs ), true );
	}

	public static function family_manageable_memorials( WP_REST_Request $request ) {
		$user_id = get_current_user_id();
		$owned = get_posts( array( 'post_type' => 'vcm_memorial', 'post_status' => array( 'publish', 'draft', 'pending' ), 'numberposts' => -1, 'author' => $user_id, 'orderby' => 'title', 'order' => 'ASC' ) );
		$collaborated = get_posts( array(
			'post_type' => 'vcm_memorial', 'post_status' => array( 'publish', 'draft', 'pending' ), 'numberposts' => -1, 'orderby' => 'title', 'order' => 'ASC',
			'meta_query' => array( 'relation' => 'OR',
				array( 'key' => '_vcmmp_collaborators', 'value' => 'i:' . $user_id . ';', 'compare' => 'LIKE' ),
				array( 'key' => '_vcmmp_collaborators', 'value' => 's:' . strlen( (string) $user_id ) . ':"' . $user_id . '";', 'compare' => 'LIKE' ),
			),
		) );
		$all = array();
		$seen = array();
		foreach ( array_merge( $owned, $collaborated ) as $post ) {
			if ( isset( $seen[$post->ID] ) ) { continue; }
			$seen[$post->ID] = true;
			$all[] = array( 'id' => (int) $post->ID, 'title' => get_the_title( $post ), 'is_owner' => (int) $post->post_author === $user_id );
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $all ) );
	}

	public static function family_relations( WP_REST_Request $request ) {
		global $wpdb;
		$user_id = get_current_user_id();
		$memorial_id = absint( $request->get_param( 'memorial_id' ) );
		if ( ! self::member_can_manage_memorial( $memorial_id, $user_id ) ) {
			return new WP_Error( 'family_forbidden', 'اجازه مدیریت نسبت‌های این صفحه را ندارید.', array( 'status' => 403 ) );
		}
		$table = $wpdb->prefix . 'vcm_family_relations';
		$rows = $wpdb->get_results( $wpdb->prepare(
			"SELECT r.id, r.relationship, r.related_memorial_id, r.is_auto, p.post_title
			 FROM {$table} r INNER JOIN {$wpdb->posts} p ON p.ID=r.related_memorial_id
			 WHERE r.memorial_id=%d ORDER BY r.created_at DESC, r.id DESC", $memorial_id
		), ARRAY_A );
		$items = array();
		foreach ( (array) $rows as $row ) {
			$items[] = array( 'id' => (int) $row['id'], 'related_memorial_id' => (int) $row['related_memorial_id'], 'title' => $row['post_title'], 'relationship' => $row['relationship'], 'is_auto' => ! empty( $row['is_auto'] ), 'url' => get_permalink( (int) $row['related_memorial_id'] ) );
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $items ) );
	}

	public static function search_family_memorials( WP_REST_Request $request ) {
		$memorial_id = absint( $request->get_param( 'memorial_id' ) );
		$term = sanitize_text_field( (string) $request->get_param( 'term' ) );
		if ( ! self::member_can_manage_memorial( $memorial_id, get_current_user_id() ) ) {
			return new WP_Error( 'family_forbidden', 'دسترسی غیرمجاز است.', array( 'status' => 403 ) );
		}
		if ( function_exists( 'mb_strlen' ) ? mb_strlen( $term, 'UTF-8' ) < 2 : strlen( $term ) < 2 ) {
			return rest_ensure_response( array( 'ok' => true, 'items' => array() ) );
		}
		$posts = get_posts( array( 'post_type' => 'vcm_memorial', 'post_status' => 'publish', 'posts_per_page' => 20, 's' => $term, 'post__not_in' => array( $memorial_id ), 'orderby' => 'title', 'order' => 'ASC' ) );
		$items = array();
		foreach ( $posts as $post ) {
			$items[] = array( 'id' => (int) $post->ID, 'title' => get_the_title( $post ), 'image' => get_the_post_thumbnail_url( $post, 'thumbnail' ) ?: '' );
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $items ) );
	}

	private static function reciprocal_family_options( $relationship ) {
		$relationship = trim( preg_replace( '/\\s+/u', ' ', (string) $relationship ) );
		$map = array(
			'همسر' => array( 'همسر' ),
			'پدر' => array( 'فرزند' ),
			'مادر' => array( 'فرزند' ),
			'فرزند' => array( 'والد' ),
			'پسر' => array( 'والد' ),
			'دختر' => array( 'والد' ),
			'والد' => array( 'فرزند' ),
			'برادر' => array( 'خواهر', 'برادر' ),
			'خواهر' => array( 'خواهر', 'برادر' ),
			'خواهر یا برادر' => array( 'خواهر', 'برادر' ),
		);
		return $map[$relationship] ?? array();
	}

	public static function preview_family_relation( WP_REST_Request $request ) {
		$memorial_id = absint( $request->get_param( 'memorial_id' ) );
		$related_id = absint( $request->get_param( 'related_id' ) );
		$relationship = sanitize_text_field( (string) $request->get_param( 'relationship' ) );
		if ( ! self::member_can_manage_memorial( $memorial_id, get_current_user_id() ) || ! $related_id || $related_id === $memorial_id || 'vcm_memorial' !== get_post_type( $related_id ) || 'publish' !== get_post_status( $related_id ) || '' === $relationship ) {
			return new WP_Error( 'family_preview_invalid', 'اطلاعات نسبت برای پیش‌نمایش معتبر نیست.', array( 'status' => 400 ) );
		}
		$options = self::reciprocal_family_options( $relationship );
		return rest_ensure_response( array( 'ok' => true, 'base_title' => get_the_title( $memorial_id ), 'related_title' => get_the_title( $related_id ), 'relationship' => $relationship, 'options' => $options, 'has_reciprocal' => ! empty( $options ) ) );
	}

	public static function add_family_relation( WP_REST_Request $request ) {
		global $wpdb;
		$user_id = get_current_user_id();
		$memorial_id = absint( $request->get_param( 'memorial_id' ) );
		$related_id = absint( $request->get_param( 'related_memorial_id' ) );
		$relationship = sanitize_text_field( (string) $request->get_param( 'relationship' ) );
		if ( ! self::member_can_manage_memorial( $memorial_id, $user_id ) ) {
			return new WP_Error( 'family_forbidden', 'اجازه مدیریت این صفحه را ندارید.', array( 'status' => 403 ) );
		}
		if ( ! $related_id || $related_id === $memorial_id || 'vcm_memorial' !== get_post_type( $related_id ) || 'publish' !== get_post_status( $related_id ) || '' === $relationship || ( function_exists( 'mb_strlen' ) ? mb_strlen( $relationship, 'UTF-8' ) : strlen( $relationship ) ) > 100 ) {
			return new WP_Error( 'invalid_relation', 'متوفی و نسبت معتبر را انتخاب کنید.', array( 'status' => 400 ) );
		}
		$table = $wpdb->prefix . 'vcm_family_relations';
		$reverse = sanitize_text_field( (string) $request->get_param( 'reciprocal_relationship' ) );
		$allowed_reverse = self::reciprocal_family_options( $relationship );
		if ( '' !== $reverse && ! in_array( $reverse, $allowed_reverse, true ) ) {
			return new WP_Error( 'invalid_reciprocal', 'نسبت معکوس انتخاب‌شده معتبر نیست.', array( 'status' => 400 ) );
		}
		$inserted = $wpdb->insert( $table, array( 'memorial_id' => $memorial_id, 'related_memorial_id' => $related_id, 'relationship' => $relationship, 'created_by' => $user_id, 'created_at' => current_time( 'mysql' ), 'is_auto' => 0 ), array( '%d', '%d', '%s', '%d', '%s', '%d' ) );
		if ( false === $inserted ) {
			return new WP_Error( 'relation_exists', 'این نسبت قبلاً ثبت شده یا ذخیره آن ناموفق بوده است.', array( 'status' => 409 ) );
		}
		$manual_relation_id = (int) $wpdb->insert_id;
		$reverse_added = false;
		if ( '' !== $reverse ) {
			$exists = $wpdb->get_var( $wpdb->prepare( "SELECT id FROM {$table} WHERE memorial_id=%d AND related_memorial_id=%d LIMIT 1", $related_id, $memorial_id ) );
			if ( ! $exists ) {
				$reverse_added = false !== $wpdb->insert( $table, array( 'memorial_id' => $related_id, 'related_memorial_id' => $memorial_id, 'relationship' => $reverse, 'created_by' => $user_id, 'created_at' => current_time( 'mysql' ), 'is_auto' => 1 ), array( '%d', '%d', '%s', '%d', '%s', '%d' ) );
			}
		}
		$message = 'نسبت خانوادگی ثبت شد.';
		if ( $reverse_added ) { $message .= ' نسبت معکوس نیز ثبت شد.'; }
		elseif ( '' !== $reverse ) { $message .= ' نسبت معکوس به دلیل وجود رابطه قبلی ثبت نشد.'; }
		return rest_ensure_response( array( 'ok' => true, 'id' => $manual_relation_id, 'reciprocal_added' => $reverse_added, 'message' => $message ) );
	}

	public static function delete_family_relation( WP_REST_Request $request ) {
		global $wpdb;
		$id = absint( $request['id'] );
		$table = $wpdb->prefix . 'vcm_family_relations';
		$row = $wpdb->get_row( $wpdb->prepare( "SELECT * FROM {$table} WHERE id=%d", $id ) );
		if ( ! $row || ! self::member_can_manage_memorial( (int) $row->memorial_id, get_current_user_id() ) ) {
			return new WP_Error( 'family_forbidden', 'اجازه حذف این نسبت را ندارید.', array( 'status' => 403 ) );
		}
		$wpdb->delete( $table, array( 'id' => $id ), array( '%d' ) );
		if ( empty( $row->is_auto ) ) {
			$wpdb->delete( $table, array( 'memorial_id' => (int) $row->related_memorial_id, 'related_memorial_id' => (int) $row->memorial_id, 'is_auto' => 1 ), array( '%d', '%d', '%d' ) );
		}
		return rest_ensure_response( array( 'ok' => true, 'message' => 'نسبت حذف شد.' ) );
	}

	public static function reply_member_note( WP_REST_Request $request ) {
		$note_id = absint( $request['id'] );
		$note = get_post( $note_id );
		$memorial_id = absint( get_post_meta( $note_id, '_vcmmp_memorial_id', true ) );
		$user_id = get_current_user_id();
		if ( ! $note || 'vcm_memorial_note' !== $note->post_type || ! $memorial_id || (int) get_post_field( 'post_author', $memorial_id ) !== $user_id ) {
			return new WP_Error( 'note_reply_forbidden', 'فقط صاحب صفحه می‌تواند به این دل‌نوشته پاسخ دهد.', array( 'status' => 403 ) );
		}
		$kind = sanitize_key( (string) $request->get_param( 'reply_kind' ) );
		$reply = 'thanks' === $kind ? 'از پیام محبت‌آمیز شما صمیمانه سپاسگزاریم.' : sanitize_textarea_field( (string) $request->get_param( 'reply' ) );
		if ( '' === $reply ) { return new WP_Error( 'note_reply_required', 'متن پاسخ را وارد کنید.', array( 'status' => 400 ) ); }
		update_post_meta( $note_id, '_vcmmp_owner_reply', $reply );
		update_post_meta( $note_id, '_vcmmp_owner_reply_date', current_time( 'mysql' ) );
		return rest_ensure_response( array( 'ok' => true, 'message' => 'پاسخ شما ثبت شد.' ) );
	}

	public static function delete_member_note( WP_REST_Request $request ) {
		$note_id = absint( $request['id'] );
		$note = get_post( $note_id );
		$memorial_id = absint( get_post_meta( $note_id, '_vcmmp_memorial_id', true ) );
		if ( ! $note || 'vcm_memorial_note' !== $note->post_type || ! self::member_can_manage_memorial( $memorial_id, get_current_user_id() ) ) {
			return new WP_Error( 'note_delete_forbidden', 'اجازه حذف این دل‌نوشته را ندارید.', array( 'status' => 403 ) );
		}
		wp_trash_post( $note_id );
		return rest_ensure_response( array( 'ok' => true, 'message' => 'دل‌نوشته حذف شد.' ) );
	}

	private static function collaboration_request_payload( $request_post, $direction ) {
		$memorial_id = absint( get_post_meta( $request_post->ID, '_vcmmp_request_memorial', true ) );
		$requester = get_userdata( (int) $request_post->post_author );
		return array(
			'id' => (int) $request_post->ID,
			'memorial_id' => $memorial_id,
			'memorial_title' => get_the_title( $memorial_id ),
			'requester_name' => $requester ? $requester->display_name : '',
			'status' => (string) get_post_meta( $request_post->ID, '_vcmmp_request_status', true ),
			'direction' => $direction,
			'date' => get_post_time( DATE_W3C, true, $request_post ),
		);
	}

	public static function member_collaboration_requests( WP_REST_Request $request ) {
		$user_id = get_current_user_id();
		$incoming_posts = get_posts( array( 'post_type' => 'vcmmp_collab_req', 'post_status' => 'private', 'numberposts' => 100, 'meta_key' => '_vcmmp_request_owner', 'meta_value' => $user_id, 'orderby' => 'date', 'order' => 'DESC' ) );
		$outgoing_posts = get_posts( array( 'post_type' => 'vcmmp_collab_req', 'post_status' => 'private', 'numberposts' => 100, 'author' => $user_id, 'orderby' => 'date', 'order' => 'DESC' ) );
		$incoming = array();
		$outgoing = array();
		foreach ( $incoming_posts as $post ) { $incoming[] = self::collaboration_request_payload( $post, 'incoming' ); }
		foreach ( $outgoing_posts as $post ) { $outgoing[] = self::collaboration_request_payload( $post, 'outgoing' ); }
		return rest_ensure_response( array( 'ok' => true, 'incoming' => $incoming, 'outgoing' => $outgoing ) );
	}

	public static function create_member_collaboration_request( WP_REST_Request $request ) {
		$user = wp_get_current_user();
		$memorial_id = absint( $request->get_param( 'memorial_id' ) );
		$memorial = get_post( $memorial_id );
		if ( ! $user->exists() ) {
			return new WP_Error( 'member_only', 'برای درخواست همکاری باید وارد حساب عضو شوید.', array( 'status' => 403 ) );
		}
		if ( ! $memorial || 'vcm_memorial' !== $memorial->post_type || 'publish' !== $memorial->post_status || (int) $memorial->post_author === (int) $user->ID || self::member_can_manage_memorial( $memorial_id, $user->ID ) ) {
			return new WP_Error( 'invalid_collaboration_request', 'این درخواست همکاری معتبر نیست.', array( 'status' => 400 ) );
		}
		$existing = get_posts( array(
			'post_type' => 'vcmmp_collab_req', 'post_status' => 'private', 'author' => $user->ID, 'numberposts' => 1,
			'meta_query' => array( array( 'key' => '_vcmmp_request_memorial', 'value' => $memorial_id ), array( 'key' => '_vcmmp_request_status', 'value' => 'pending' ) ),
		) );
		if ( $existing ) { return rest_ensure_response( array( 'ok' => true, 'message' => 'درخواست همکاری شما قبلاً ارسال شده است.' ) ); }
		$request_id = wp_insert_post( array( 'post_type' => 'vcmmp_collab_req', 'post_status' => 'private', 'post_title' => 'درخواست همکاری برای ' . get_the_title( $memorial_id ), 'post_author' => $user->ID ), true );
		if ( is_wp_error( $request_id ) || ! $request_id ) { return new WP_Error( 'collaboration_save_failed', 'ثبت درخواست همکاری انجام نشد.', array( 'status' => 500 ) ); }
		update_post_meta( $request_id, '_vcmmp_request_memorial', $memorial_id );
		update_post_meta( $request_id, '_vcmmp_request_owner', (int) $memorial->post_author );
		update_post_meta( $request_id, '_vcmmp_request_status', 'pending' );
		update_post_meta( $request_id, '_vcmmp_request_name', $user->display_name );
		return new WP_REST_Response( array( 'ok' => true, 'id' => (int) $request_id, 'message' => 'درخواست همکاری برای صاحب صفحه ارسال شد.' ), 201 );
	}

	public static function review_member_collaboration_request( WP_REST_Request $request ) {
		$request_id = absint( $request['id'] );
		$decision = sanitize_key( (string) $request->get_param( 'decision' ) );
		$collaboration = get_post( $request_id );
		$owner_id = absint( get_post_meta( $request_id, '_vcmmp_request_owner', true ) );
		$memorial_id = absint( get_post_meta( $request_id, '_vcmmp_request_memorial', true ) );
		if ( ! $collaboration || 'vcmmp_collab_req' !== $collaboration->post_type || ( get_current_user_id() !== $owner_id && ! current_user_can( 'manage_options' ) ) ) {
			return new WP_Error( 'collaboration_forbidden', 'اجازه بررسی این درخواست را ندارید.', array( 'status' => 403 ) );
		}
		if ( ! in_array( $decision, array( 'approved', 'rejected' ), true ) || 'pending' !== get_post_meta( $request_id, '_vcmmp_request_status', true ) ) {
			return new WP_Error( 'collaboration_state_invalid', 'وضعیت درخواست قابل تغییر نیست.', array( 'status' => 409 ) );
		}
		update_post_meta( $request_id, '_vcmmp_request_status', $decision );
		if ( 'approved' === $decision ) {
			$collaborators = get_post_meta( $memorial_id, '_vcmmp_collaborators', true );
			if ( ! is_array( $collaborators ) ) { $collaborators = array(); }
			$requester_id = (int) $collaboration->post_author;
			if ( $requester_id && ! in_array( $requester_id, array_map( 'intval', $collaborators ), true ) ) {
				$collaborators[] = $requester_id;
				update_post_meta( $memorial_id, '_vcmmp_collaborators', array_values( array_unique( array_map( 'intval', $collaborators ) ) ) );
			}
		}
		return rest_ensure_response( array( 'ok' => true, 'status' => $decision, 'message' => 'وضعیت درخواست همکاری ثبت شد.' ) );
	}

	private static function ceremony_announcement_options() {
		return wp_parse_args( get_option( 'vcmca_v2_options', array() ), array( 'mode' => 'free', 'price' => '0', 'card_owner' => '', 'card_number' => '', 'category_id' => 0 ) );
	}

	private static function ceremony_types() {
		return array( 'funeral' => 'تشییع و خاکسپاری', 'third' => 'مراسم سوم', 'seventh' => 'مراسم هفتم', 'fortieth' => 'مراسم چهلم', 'anniversary' => 'سالگرد', 'mourning' => 'مراسم ختم', 'other' => 'سایر مراسم' );
	}

	private static function normalize_ceremony_date( $value ) {
		$value = trim( (string) $value );
		$value = strtr( $value, array( '۰'=>'0','۱'=>'1','۲'=>'2','۳'=>'3','۴'=>'4','۵'=>'5','۶'=>'6','۷'=>'7','۸'=>'8','۹'=>'9','٠'=>'0','١'=>'1','٢'=>'2','٣'=>'3','٤'=>'4','٥'=>'5','٦'=>'6','٧'=>'7','٨'=>'8','٩'=>'9','-'=>'/','.'=>'/', '\\'=>'/' ) );
		if ( ! preg_match( '/^(1[34][0-9]{2})\/([0-9]{1,2})\/([0-9]{1,2})$/', $value, $m ) ) { return false; }
		$month = (int) $m[2]; $day = (int) $m[3];
		if ( $month < 1 || $month > 12 || $day < 1 || $day > ( $month <= 6 ? 31 : 30 ) ) { return false; }
		return sprintf( '%04d/%02d/%02d', (int) $m[1], $month, $day );
	}

	public static function member_announcements_form( WP_REST_Request $request ) {
		$options = self::ceremony_announcement_options();
		return rest_ensure_response( array(
			'ok' => true,
			'mode' => 'paid' === ( $options['mode'] ?? 'free' ) ? 'paid' : 'free',
			'price' => absint( $options['price'] ?? 0 ),
			'card_number' => sanitize_text_field( $options['card_number'] ?? '' ),
			'card_owner' => sanitize_text_field( $options['card_owner'] ?? '' ),
			'ceremony_types' => self::ceremony_types(),
		) );
	}

	public static function member_announcements( WP_REST_Request $request ) {
		$posts = get_posts( array( 'post_type' => 'vcmca_announcement', 'post_status' => 'private', 'numberposts' => 100, 'author' => get_current_user_id(), 'orderby' => 'date', 'order' => 'DESC' ) );
		$items = array();
		foreach ( $posts as $post ) {
			$state = (string) get_post_meta( $post->ID, '_vcmca_state', true );
			$published_id = absint( get_post_meta( $post->ID, '_vcmca_published_id', true ) );
			$items[] = array(
				'id' => (int) $post->ID, 'title' => get_the_title( $post ),
				'state' => $state, 'tracking_code' => (string) get_post_meta( $post->ID, '_vcmca_tracking_code', true ),
				'ceremony_type' => (string) get_post_meta( $post->ID, '_vcmca_ceremony_type', true ),
				'ceremony_label' => (string) get_post_meta( $post->ID, '_vcmca_ceremony_label', true ),
				'ceremony_date' => (string) get_post_meta( $post->ID, '_vcmca_ceremony_date', true ),
				'image' => wp_get_attachment_image_url( absint( get_post_meta( $post->ID, '_vcmca_attachment_id', true ) ), 'medium' ) ?: '',
				'published_url' => $published_id ? get_permalink( $published_id ) : '',
			);
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $items ) );
	}

	private static function publish_member_ceremony_announcement( $title, $attachment_id, $author_id, $category_id, $ceremony_type, $ceremony_date ) {
		$image_url = wp_get_attachment_url( $attachment_id );
		if ( ! $image_url ) { return new WP_Error( 'announcement_image_missing', 'تصویر اعلامیه پیدا نشد.' ); }
		$content = '<p style="text-align:center"><img src="' . esc_url( $image_url ) . '" alt="' . esc_attr( $title ) . '" style="display:block;margin:0 auto;max-width:100%;height:auto" /></p>';
		$content .= '<p style="text-align:center;font-weight:700;margin:16px 0">تاریخ برگزاری مراسم: ' . esc_html( $ceremony_date ) . '</p>';
		$post_id = wp_insert_post( array( 'post_type' => 'post', 'post_status' => 'publish', 'post_title' => $title, 'post_content' => $content, 'post_author' => $author_id ), true );
		if ( is_wp_error( $post_id ) ) { return $post_id; }
		set_post_thumbnail( $post_id, $attachment_id );
		update_post_meta( $post_id, '_vcmca_is_ceremony_announcement', '1' );
		update_post_meta( $post_id, '_vcmca_ceremony_date', $ceremony_date );
		$types = self::ceremony_types();
		update_post_meta( $post_id, '_vcmca_ceremony_type', $ceremony_type );
		update_post_meta( $post_id, '_vcmca_ceremony_label', $types[$ceremony_type] );
		if ( $category_id && term_exists( $category_id, 'category' ) ) { wp_set_post_categories( $post_id, array( $category_id ) ); }
		return (int) $post_id;
	}

	public static function create_member_announcement( WP_REST_Request $request ) {
		$user = wp_get_current_user();
		if ( ! $user->exists() || ! post_type_exists( 'vcmca_announcement' ) ) {
			return new WP_Error( 'announcement_member_only', 'ثبت اعلامیه فقط برای اعضای واردشده مجاز است.', array( 'status' => 403 ) );
		}
		$title = sanitize_text_field( (string) $request->get_param( 'title' ) );
		$type = sanitize_key( (string) $request->get_param( 'ceremony_type' ) );
		$types = self::ceremony_types();
		$date = self::normalize_ceremony_date( $request->get_param( 'ceremony_date' ) );
		if ( '' === $title || ! isset( $types[$type] ) || false === $date ) {
			return new WP_Error( 'announcement_fields_invalid', 'عنوان، نوع مراسم و تاریخ شمسی معتبر را وارد کنید.', array( 'status' => 400 ) );
		}
		$files = $request->get_file_params();
		if ( empty( $files['image_file']['name'] ) ) { return new WP_Error( 'announcement_image_required', 'انتخاب تصویر اعلامیه الزامی است.', array( 'status' => 400 ) ); }
		$file = $files['image_file'];
		if ( ! empty( $file['error'] ) || (int) ( $file['size'] ?? 0 ) > 5 * MB_IN_BYTES ) { return new WP_Error( 'announcement_image_invalid', 'تصویر اعلامیه نامعتبر است یا حجم آن بیشتر از ۵ مگابایت است.', array( 'status' => 413 ) ); }
		$filetype = wp_check_filetype_and_ext( $file['tmp_name'], $file['name'], array( 'jpg|jpeg|jpe' => 'image/jpeg', 'png' => 'image/png', 'webp' => 'image/webp' ) );
		if ( empty( $filetype['type'] ) || ! in_array( $filetype['type'], array( 'image/jpeg', 'image/png', 'image/webp' ), true ) ) { return new WP_Error( 'announcement_image_format', 'فقط فرمت‌های JPG، PNG و WebP مجاز هستند.', array( 'status' => 400 ) ); }
		$_FILES['image_file'] = $file;
		require_once ABSPATH . 'wp-admin/includes/file.php';
		require_once ABSPATH . 'wp-admin/includes/media.php';
		require_once ABSPATH . 'wp-admin/includes/image.php';
		$attachment_id = media_handle_upload( 'image_file', 0 );
		unset( $_FILES['image_file'] );
		if ( is_wp_error( $attachment_id ) ) { return new WP_Error( 'announcement_upload_failed', $attachment_id->get_error_message(), array( 'status' => 400 ) ); }
		$options = self::ceremony_announcement_options();
		$request_id = wp_insert_post( array( 'post_type' => 'vcmca_announcement', 'post_status' => 'private', 'post_title' => $title, 'post_author' => $user->ID ), true );
		if ( is_wp_error( $request_id ) || ! $request_id ) { wp_delete_attachment( $attachment_id, true ); return new WP_Error( 'announcement_save_failed', 'ثبت درخواست اعلامیه انجام نشد.', array( 'status' => 500 ) ); }
		update_post_meta( $request_id, '_vcmca_attachment_id', (int) $attachment_id );
		update_post_meta( $request_id, '_vcmca_ceremony_type', $type );
		update_post_meta( $request_id, '_vcmca_ceremony_label', $types[$type] );
		update_post_meta( $request_id, '_vcmca_ceremony_date', $date );
		if ( 'paid' === ( $options['mode'] ?? 'free' ) ) {
			update_post_meta( $request_id, '_vcmca_state', 'awaiting_payment' );
			return new WP_REST_Response( array( 'ok' => true, 'id' => (int) $request_id, 'state' => 'awaiting_payment', 'message' => 'اعلامیه ثبت شد؛ شماره پیگیری واریز را ارسال کنید.', 'price' => absint( $options['price'] ?? 0 ), 'card_number' => sanitize_text_field( $options['card_number'] ?? '' ), 'card_owner' => sanitize_text_field( $options['card_owner'] ?? '' ) ), 201 );
		}
		$published_id = self::publish_member_ceremony_announcement( $title, (int) $attachment_id, (int) $user->ID, absint( $options['category_id'] ?? 0 ), $type, $date );
		if ( is_wp_error( $published_id ) ) { wp_delete_attachment( $attachment_id, true ); wp_delete_post( $request_id, true ); return $published_id; }
		update_post_meta( $request_id, '_vcmca_state', 'published' );
		update_post_meta( $request_id, '_vcmca_published_id', $published_id );
		return new WP_REST_Response( array( 'ok' => true, 'id' => (int) $request_id, 'state' => 'published', 'message' => 'اعلامیه منتشر شد.' ), 201 );
	}

	public static function track_member_announcement( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		$post = get_post( $id );
		$code = sanitize_text_field( (string) $request->get_param( 'tracking_code' ) );
		if ( ! $post || 'vcmca_announcement' !== $post->post_type || (int) $post->post_author !== get_current_user_id() ) {
			return new WP_Error( 'announcement_tracking_forbidden', 'این درخواست متعلق به حساب شما نیست.', array( 'status' => 403 ) );
		}
		if ( '' === $code || 'awaiting_payment' !== get_post_meta( $id, '_vcmca_state', true ) ) {
			return new WP_Error( 'announcement_tracking_invalid', 'در حال حاضر امکان ثبت شماره پیگیری وجود ندارد.', array( 'status' => 400 ) );
		}
		update_post_meta( $id, '_vcmca_tracking_code', $code );
		update_post_meta( $id, '_vcmca_state', 'pending_review' );
		return rest_ensure_response( array( 'ok' => true, 'message' => 'شماره پیگیری برای بررسی مدیر ارسال شد.' ) );
	}

	private static function member_ad_options() {
		return wp_parse_args( get_option( 'vcmad_v1_options', array() ), array( 'mode' => 'free', 'price' => '0', 'ad_duration_days' => 30, 'card_owner' => '', 'card_number' => '', 'category_id' => 0 ) );
	}

	private static function member_ad_state_label( $state ) {
		$labels = array(
			'awaiting_payment' => 'منتظر ارسال شماره پیگیری',
			'pending_review' => 'در انتظار تأیید مدیر',
			'awaiting_renewal_payment' => 'منتظر پرداخت تمدید',
			'pending_renewal_review' => 'در انتظار تأیید تمدید',
			'published' => 'منتشرشده',
			'expired' => 'مدت تبلیغ به پایان رسیده',
			'rejected' => 'رد شده',
		);
		return $labels[$state] ?? $state;
	}

	public static function member_ads_form( WP_REST_Request $request ) {
		$options = self::member_ad_options();
		return rest_ensure_response( array(
			'ok' => true,
			'mode' => 'paid' === ( $options['mode'] ?? 'free' ) ? 'paid' : 'free',
			'price' => absint( $options['price'] ?? 0 ),
			'duration_days' => max( 1, absint( $options['ad_duration_days'] ?? 30 ) ),
			'card_number' => sanitize_text_field( $options['card_number'] ?? '' ),
			'card_owner' => sanitize_text_field( $options['card_owner'] ?? '' ),
		) );
	}

	public static function member_ads( WP_REST_Request $request ) {
		$posts = get_posts( array( 'post_type' => 'vcmad_request', 'post_status' => array( 'private', 'publish', 'draft', 'pending' ), 'numberposts' => 100, 'author' => get_current_user_id(), 'orderby' => 'date', 'order' => 'DESC' ) );
		$items = array();
		foreach ( $posts as $post ) {
			$state = (string) get_post_meta( $post->ID, '_vcmad_state', true );
			$published_id = absint( get_post_meta( $post->ID, '_vcmad_published_id', true ) );
			$items[] = array(
				'id' => (int) $post->ID,
				'title' => $post->post_title,
				'subtitle' => (string) get_post_meta( $post->ID, '_vcmad_subtitle', true ),
				'ad_text' => (string) get_post_meta( $post->ID, '_vcmad_ad_text', true ),
				'phone' => (string) get_post_meta( $post->ID, '_vcmad_phone', true ),
				'address' => (string) get_post_meta( $post->ID, '_vcmad_address', true ),
				'state' => $state,
				'state_label' => self::member_ad_state_label( $state ),
				'tracking_code' => (string) get_post_meta( $post->ID, '_vcmad_tracking_code', true ),
				'published_url' => $published_id ? get_permalink( $published_id ) : '',
				'expires_at' => absint( get_post_meta( $post->ID, '_vcmad_expires_at', true ) ),
			);
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $items ) );
	}

	private static function publish_member_ad_post( $request_post, $attachment_id ) {
		$title = get_the_title( $request_post );
		$subtitle = sanitize_text_field( (string) get_post_meta( $request_post->ID, '_vcmad_subtitle', true ) );
		$ad_text = sanitize_textarea_field( (string) get_post_meta( $request_post->ID, '_vcmad_ad_text', true ) );
		$phone = sanitize_text_field( (string) get_post_meta( $request_post->ID, '_vcmad_phone', true ) );
		$address = sanitize_text_field( (string) get_post_meta( $request_post->ID, '_vcmad_address', true ) );
		$content = '<article class="yhm-native-ad" dir="rtl"><h2>' . esc_html( $title ) . '</h2>';
		if ( $subtitle ) { $content .= '<h3>' . esc_html( $subtitle ) . '</h3>'; }
		if ( $attachment_id ) { $image_url = wp_get_attachment_image_url( $attachment_id, 'large' ); if ( $image_url ) { $content .= '<p><img src="' . esc_url( $image_url ) . '" alt="' . esc_attr( $title ) . '" /></p>'; } }
		if ( $ad_text ) { $content .= '<p>' . nl2br( esc_html( $ad_text ) ) . '</p>'; }
		if ( $phone ) { $tel = preg_replace( '/[^0-9+]/', '', $phone ); $content .= '<p>شماره تماس: <a href="tel:' . esc_attr( $tel ) . '">' . esc_html( $phone ) . '</a></p>'; }
		if ( $address ) { $content .= '<p>نشانی: ' . esc_html( $address ) . '</p>'; }
		$content .= '</article>';
		$published_id = absint( get_post_meta( $request_post->ID, '_vcmad_published_id', true ) );
		$post_data = array( 'post_type' => 'post', 'post_status' => 'publish', 'post_title' => $title, 'post_content' => $content, 'post_author' => (int) $request_post->post_author );
		if ( $published_id && get_post( $published_id ) ) { $post_data['ID'] = $published_id; }
		$result = wp_insert_post( $post_data, true );
		if ( is_wp_error( $result ) ) { return $result; }
		if ( $attachment_id ) { set_post_thumbnail( $result, $attachment_id ); }
		$options = self::member_ad_options();
		$category_id = absint( $options['category_id'] ?? 0 );
		if ( ! $category_id || ! term_exists( $category_id, 'category' ) ) {
			$term = get_category_by_slug( 'advertisements' );
			if ( ! $term ) { $term = get_category_by_slug( 'advertising' ); }
			$category_id = $term ? (int) $term->term_id : 0;
		}
		if ( $category_id ) { wp_set_post_categories( $result, array( $category_id ) ); }
		return (int) $result;
	}

	public static function create_member_ad( WP_REST_Request $request ) {
		$user = wp_get_current_user();
		if ( ! $user->exists() || ! post_type_exists( 'vcmad_request' ) ) {
			return new WP_Error( 'ads_member_only', 'ثبت تبلیغ فقط برای اعضای واردشده مجاز است.', array( 'status' => 403 ) );
		}
		$title = sanitize_text_field( (string) $request->get_param( 'title' ) );
		$subtitle = sanitize_text_field( (string) $request->get_param( 'subtitle' ) );
		$ad_text = sanitize_textarea_field( (string) $request->get_param( 'ad_text' ) );
		$phone = sanitize_text_field( (string) $request->get_param( 'phone' ) );
		$address = sanitize_text_field( (string) $request->get_param( 'address' ) );
		if ( '' === $title || ( '' === $subtitle && '' === $ad_text && '' === $phone && '' === $address && empty( $request->get_file_params()['image_file']['name'] ) ) ) {
			return new WP_Error( 'ad_fields_required', 'عنوان تبلیغ و حداقل یکی از بخش‌های دیگر لازم است.', array( 'status' => 400 ) );
		}
		$attachment_id = 0;
		$files = $request->get_file_params();
		if ( ! empty( $files['image_file']['name'] ) ) {
			$file = $files['image_file'];
			if ( (int) ( $file['size'] ?? 0 ) > 5 * MB_IN_BYTES || ! empty( $file['error'] ) ) {
				return new WP_Error( 'ad_image_invalid', 'تصویر تبلیغ نامعتبر یا بزرگ‌تر از ۵ مگابایت است.', array( 'status' => 413 ) );
			}
			$filetype = wp_check_filetype_and_ext( $file['tmp_name'], $file['name'], array( 'jpg|jpeg|jpe' => 'image/jpeg', 'png' => 'image/png', 'webp' => 'image/webp' ) );
			if ( empty( $filetype['type'] ) || ! in_array( $filetype['type'], array( 'image/jpeg', 'image/png', 'image/webp' ), true ) ) {
				return new WP_Error( 'ad_image_format', 'فقط فرمت‌های JPG، PNG و WebP مجاز هستند.', array( 'status' => 400 ) );
			}
			$_FILES['image_file'] = $file;
			require_once ABSPATH . 'wp-admin/includes/file.php';
			require_once ABSPATH . 'wp-admin/includes/media.php';
			require_once ABSPATH . 'wp-admin/includes/image.php';
			$uploaded = media_handle_upload( 'image_file', 0 );
			unset( $_FILES['image_file'] );
			if ( is_wp_error( $uploaded ) ) { return new WP_Error( 'ad_image_upload_failed', $uploaded->get_error_message(), array( 'status' => 400 ) ); }
			$attachment_id = (int) $uploaded;
		}
		$request_id = wp_insert_post( array( 'post_type' => 'vcmad_request', 'post_status' => 'private', 'post_title' => $title, 'post_author' => $user->ID ), true );
		if ( is_wp_error( $request_id ) || ! $request_id ) {
			if ( $attachment_id ) { wp_delete_attachment( $attachment_id, true ); }
			return new WP_Error( 'ad_save_failed', 'ثبت درخواست تبلیغ انجام نشد.', array( 'status' => 500 ) );
		}
		foreach ( array( 'subtitle' => $subtitle, 'ad_text' => $ad_text, 'phone' => $phone, 'address' => $address ) as $key => $value ) { update_post_meta( $request_id, '_vcmad_' . $key, $value ); }
		update_post_meta( $request_id, '_vcmad_attachment_id', $attachment_id );
		$options = self::member_ad_options();
		if ( 'paid' === ( $options['mode'] ?? 'free' ) ) {
			update_post_meta( $request_id, '_vcmad_state', 'awaiting_payment' );
			return new WP_REST_Response( array( 'ok' => true, 'id' => (int) $request_id, 'state' => 'awaiting_payment', 'message' => 'تبلیغ ثبت شد؛ شماره پیگیری واریز را ارسال کنید.', 'price' => absint( $options['price'] ?? 0 ), 'card_number' => sanitize_text_field( $options['card_number'] ?? '' ), 'card_owner' => sanitize_text_field( $options['card_owner'] ?? '' ) ), 201 );
		}
		update_post_meta( $request_id, '_vcmad_state', 'published' );
		$published_id = self::publish_member_ad_post( get_post( $request_id ), $attachment_id );
		if ( is_wp_error( $published_id ) ) { if ( $attachment_id ) { wp_delete_attachment( $attachment_id, true ); } wp_delete_post( $request_id, true ); return $published_id; }
		update_post_meta( $request_id, '_vcmad_published_id', $published_id );
		$duration = max( 1, min( 3650, absint( $options['ad_duration_days'] ?? 30 ) ) );
		update_post_meta( $request_id, '_vcmad_expires_at', current_time( 'timestamp' ) + $duration * DAY_IN_SECONDS );
		return new WP_REST_Response( array( 'ok' => true, 'id' => (int) $request_id, 'state' => 'published', 'message' => 'تبلیغ شما منتشر شد.' ), 201 );
	}

	public static function track_member_ad_payment( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		$post = get_post( $id );
		$code = sanitize_text_field( (string) $request->get_param( 'tracking_code' ) );
		$state = (string) get_post_meta( $id, '_vcmad_state', true );
		if ( ! $post || 'vcmad_request' !== $post->post_type || (int) $post->post_author !== get_current_user_id() ) {
			return new WP_Error( 'ad_tracking_forbidden', 'این درخواست متعلق به حساب شما نیست.', array( 'status' => 403 ) );
		}
		if ( '' === $code || ! in_array( $state, array( 'awaiting_payment', 'awaiting_renewal_payment' ), true ) ) {
			return new WP_Error( 'ad_tracking_invalid', 'در حال حاضر امکان ثبت این شماره پیگیری وجود ندارد.', array( 'status' => 400 ) );
		}
		update_post_meta( $id, '_vcmad_tracking_code', $code );
		update_post_meta( $id, '_vcmad_state', 'awaiting_renewal_payment' === $state ? 'pending_renewal_review' : 'pending_review' );
		update_post_meta( $id, '_vcmad_tracking_submitted_at', current_time( 'timestamp' ) );
		return rest_ensure_response( array( 'ok' => true, 'message' => 'شماره پیگیری برای بررسی مدیر ارسال شد.' ) );
	}

	public static function renew_member_ad( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		$post = get_post( $id );
		if ( ! $post || 'vcmad_request' !== $post->post_type || (int) $post->post_author !== get_current_user_id() ) {
			return new WP_Error( 'ad_renew_forbidden', 'این آگهی متعلق به حساب شما نیست.', array( 'status' => 403 ) );
		}
		$state = (string) get_post_meta( $id, '_vcmad_state', true );
		if ( ! in_array( $state, array( 'published', 'expired' ), true ) ) {
			return new WP_Error( 'ad_renew_invalid', 'این آگهی در وضعیت قابل تمدید نیست.', array( 'status' => 409 ) );
		}
		$options = self::member_ad_options();
		if ( 'paid' === ( $options['mode'] ?? 'free' ) ) {
			update_post_meta( $id, '_vcmad_state', 'awaiting_renewal_payment' );
			delete_post_meta( $id, '_vcmad_tracking_code' );
			return rest_ensure_response( array( 'ok' => true, 'state' => 'awaiting_renewal_payment', 'message' => 'درخواست تمدید ثبت شد؛ پس از واریز شماره پیگیری را ارسال کنید.', 'price' => absint( $options['price'] ?? 0 ), 'card_number' => sanitize_text_field( $options['card_number'] ?? '' ), 'card_owner' => sanitize_text_field( $options['card_owner'] ?? '' ) ) );
		}
		$published_id = self::publish_member_ad_post( $post, absint( get_post_meta( $id, '_vcmad_attachment_id', true ) ) );
		if ( is_wp_error( $published_id ) ) { return $published_id; }
		$duration = max( 1, min( 3650, absint( $options['ad_duration_days'] ?? 30 ) ) );
		update_post_meta( $id, '_vcmad_published_id', $published_id );
		update_post_meta( $id, '_vcmad_expires_at', current_time( 'timestamp' ) + $duration * DAY_IN_SECONDS );
		update_post_meta( $id, '_vcmad_state', 'published' );
		delete_post_meta( $id, '_vcmad_expired_at' );
		return rest_ensure_response( array( 'ok' => true, 'state' => 'published', 'message' => 'آگهی تمدید و منتشر شد.' ) );
	}

	private static function ticket_tables() {
		global $wpdb;
		return array( $wpdb->prefix . 'vcm_tickets', $wpdb->prefix . 'vcm_ticket_replies' );
	}

	/** Upload an optional ticket attachment with the same formats and size limit as the website plugin. */
	private static function ticket_attachment( WP_REST_Request $request ) {
		$files = $request->get_file_params();
		if ( empty( $files['attachment']['name'] ) ) { return ''; }
		$file = $files['attachment'];
		$settings = wp_parse_args( get_option( 'vcmst_settings', array() ), array( 'max_upload' => 5 ) );
		$max_bytes = max( 1, absint( $settings['max_upload'] ?? 5 ) ) * MB_IN_BYTES;
		if ( ! empty( $file['error'] ) || (int) ( $file['size'] ?? 0 ) > $max_bytes ) {
			return new WP_Error( 'ticket_attachment_size', 'فایل پیوست نامعتبر است یا از حجم مجاز بیشتر است.', array( 'status' => 413 ) );
		}
		require_once ABSPATH . 'wp-admin/includes/file.php';
		$overrides = array(
			'test_form' => false,
			'mimes' => array( 'jpg|jpeg' => 'image/jpeg', 'png' => 'image/png', 'webp' => 'image/webp', 'pdf' => 'application/pdf' ),
		);
		$uploaded = wp_handle_upload( $file, $overrides );
		if ( isset( $uploaded['error'] ) || empty( $uploaded['url'] ) ) {
			return new WP_Error( 'ticket_attachment_failed', sanitize_text_field( $uploaded['error'] ?? 'بارگذاری پیوست انجام نشد.' ), array( 'status' => 400 ) );
		}
		return esc_url_raw( $uploaded['url'] );
	}

	public static function member_ticket_form( WP_REST_Request $request ) {
		$defaults = array( 'departments' => array( array( 'id' => 'support', 'name' => 'پشتیبانی عمومی' ) ), 'fields' => array() );
		$settings = wp_parse_args( get_option( 'vcmst_settings', array() ), $defaults );
		return rest_ensure_response( array( 'ok' => true, 'departments' => array_values( (array) $settings['departments'] ), 'fields' => array_values( (array) $settings['fields'] ), 'priorities' => array( 'low' => 'کم', 'normal' => 'عادی', 'high' => 'زیاد', 'urgent' => 'فوری' ) ) );
	}

	public static function member_tickets( WP_REST_Request $request ) {
		global $wpdb;
		list( $tickets ) = self::ticket_tables();
		$rows = $wpdb->get_results( $wpdb->prepare( "SELECT id,ticket_number,subject,department,priority,status,created_at,updated_at,user_unread FROM {$tickets} WHERE user_id=%d ORDER BY updated_at DESC", get_current_user_id() ), ARRAY_A );
		return rest_ensure_response( array( 'ok' => true, 'items' => $rows ?: array() ) );
	}

	public static function create_member_ticket( WP_REST_Request $request ) {
		global $wpdb;
		list( $tickets, $replies ) = self::ticket_tables();
		$subject = sanitize_text_field( (string) $request->get_param( 'subject' ) );
		$message = sanitize_textarea_field( (string) $request->get_param( 'message' ) );
		$settings = wp_parse_args( get_option( 'vcmst_settings', array() ), array( 'departments' => array( array( 'id' => 'support', 'name' => 'پشتیبانی عمومی' ) ), 'fields' => array() ) );
		$department = sanitize_key( (string) $request->get_param( 'department' ) );
		$valid_departments = array_column( (array) $settings['departments'], 'id' );
		if ( ! $subject || ! $message ) { return new WP_Error( 'ticket_required', 'موضوع و شرح درخواست الزامی است.', array( 'status' => 400 ) ); }
		if ( ! in_array( $department, $valid_departments, true ) ) { $department = $valid_departments[0] ?? 'support'; }
		$custom_fields = $request->get_param( 'custom_fields' );
		if ( is_string( $custom_fields ) ) { $decoded_fields = json_decode( $custom_fields, true ); $custom_fields = is_array( $decoded_fields ) ? $decoded_fields : array(); }
		$custom_fields = is_array( $custom_fields ) ? $custom_fields : array();
		foreach ( (array) $settings['fields'] as $field ) {
			$field_id = sanitize_key( $field['id'] ?? '' );
			$field_label = sanitize_text_field( $field['label'] ?? $field_id );
			$value = isset( $custom_fields[$field_id] ) ? sanitize_text_field( (string) $custom_fields[$field_id] ) : '';
			if ( ! empty( $field['required'] ) && '' === $value ) {
				return new WP_Error( 'ticket_field_required', 'تکمیل فیلد «' . $field_label . '» الزامی است.', array( 'status' => 400 ) );
			}
			if ( '' !== $value ) { $message .= "\\n\\n" . $field_label . ': ' . $value; }
		}
		$priority = sanitize_key( (string) $request->get_param( 'priority' ) );
		if ( ! in_array( $priority, array( 'low', 'normal', 'high', 'urgent' ), true ) ) { $priority = 'normal'; }
		$attachment = self::ticket_attachment( $request );
		if ( is_wp_error( $attachment ) ) { return $attachment; }
		$now = current_time( 'mysql' );
		$ok = $wpdb->insert( $tickets, array( 'user_id' => get_current_user_id(), 'subject' => $subject, 'department' => $department, 'priority' => $priority, 'status' => 'new', 'created_at' => $now, 'updated_at' => $now, 'admin_unread' => 1 ) );
		if ( false === $ok ) { return new WP_Error( 'ticket_save_failed', 'ثبت تیکت انجام نشد.', array( 'status' => 500 ) ); }
		$id = (int) $wpdb->insert_id;
		$number = 'TKT-' . str_pad( (string) $id, 6, '0', STR_PAD_LEFT );
		$wpdb->update( $tickets, array( 'ticket_number' => $number ), array( 'id' => $id ) );
		$saved = $wpdb->insert( $replies, array( 'ticket_id' => $id, 'sender_id' => get_current_user_id(), 'sender_role' => 'user', 'message' => $message, 'attachment_url' => $attachment, 'created_at' => $now ) );
		if ( false === $saved ) { $wpdb->delete( $tickets, array( 'id' => $id ), array( '%d' ) ); return new WP_Error( 'ticket_message_failed', 'متن تیکت ذخیره نشد.', array( 'status' => 500 ) ); }
		return new WP_REST_Response( array( 'ok' => true, 'id' => $id, 'ticket_number' => $number, 'message' => 'تیکت ثبت شد.' ), 201 );
	}

	private static function owned_ticket( $ticket_id ) {
		global $wpdb;
		list( $tickets ) = self::ticket_tables();
		return $wpdb->get_row( $wpdb->prepare( "SELECT * FROM {$tickets} WHERE id=%d AND user_id=%d", absint( $ticket_id ), get_current_user_id() ) );
	}

	public static function member_ticket_detail( WP_REST_Request $request ) {
		global $wpdb;
		$ticket = self::owned_ticket( $request['id'] );
		if ( ! $ticket ) { return new WP_Error( 'ticket_not_found', 'تیکت پیدا نشد.', array( 'status' => 404 ) ); }
		list( $tickets, $replies ) = self::ticket_tables();
		$wpdb->update( $tickets, array( 'user_unread' => 0 ), array( 'id' => (int) $ticket->id ) );
		$messages = $wpdb->get_results( $wpdb->prepare( "SELECT id,sender_role,message,attachment_url,created_at FROM {$replies} WHERE ticket_id=%d ORDER BY id ASC", (int) $ticket->id ), ARRAY_A );
		return rest_ensure_response( array( 'ok' => true, 'ticket' => $ticket, 'messages' => $messages ?: array() ) );
	}

	public static function reply_member_ticket( WP_REST_Request $request ) {
		global $wpdb;
		$ticket = self::owned_ticket( $request['id'] );
		$message = sanitize_textarea_field( (string) $request->get_param( 'message' ) );
		if ( ! $ticket ) { return new WP_Error( 'ticket_not_found', 'تیکت پیدا نشد.', array( 'status' => 404 ) ); }
		if ( 'closed' === $ticket->status ) { return new WP_Error( 'ticket_closed', 'این تیکت بسته شده است.', array( 'status' => 409 ) ); }
		if ( '' === $message ) { return new WP_Error( 'message_required', 'متن پاسخ را وارد کنید.', array( 'status' => 400 ) ); }
		list( $tickets, $replies ) = self::ticket_tables();
		$attachment = self::ticket_attachment( $request );
		if ( is_wp_error( $attachment ) ) { return $attachment; }
		$ok = $wpdb->insert( $replies, array( 'ticket_id' => (int) $ticket->id, 'sender_id' => get_current_user_id(), 'sender_role' => 'user', 'message' => $message, 'attachment_url' => $attachment, 'created_at' => current_time( 'mysql' ) ) );
		if ( false === $ok ) { return new WP_Error( 'reply_failed', 'ارسال پاسخ ناموفق بود.', array( 'status' => 500 ) ); }
		$wpdb->update( $tickets, array( 'status' => 'in_progress', 'updated_at' => current_time( 'mysql' ), 'admin_unread' => 1, 'user_unread' => 0 ), array( 'id' => (int) $ticket->id ) );
		return rest_ensure_response( array( 'ok' => true, 'message' => 'پاسخ ارسال شد.' ) );
	}

	public static function toggle_member_ticket( WP_REST_Request $request ) {
		global $wpdb;
		$ticket = self::owned_ticket( $request['id'] );
		if ( ! $ticket ) { return new WP_Error( 'ticket_not_found', 'تیکت پیدا نشد.', array( 'status' => 404 ) ); }
		list( $tickets ) = self::ticket_tables();
		$status = 'closed' === $ticket->status ? 'new' : 'closed';
		$wpdb->update( $tickets, array( 'status' => $status, 'updated_at' => current_time( 'mysql' ), 'admin_unread' => 1 ), array( 'id' => (int) $ticket->id ) );
		return rest_ensure_response( array( 'ok' => true, 'status' => $status ) );
	}

	/** Upload memorial portrait and gravestone images using the same WordPress media handlers as the VCM form. */
	public static function upload_memorial_images( WP_REST_Request $request ) {
		$user_id = get_current_user_id();
		$id = absint( $request->get_param( 'id' ) );
		$post = get_post( $id );
		if ( ! $user_id || ! in_array( 'vcm_member', (array) wp_get_current_user()->roles, true ) ) {
			return new WP_Error( 'member_only', 'این عملیات فقط برای اعضای آرامستان مجاز است.', array( 'status' => 403 ) );
		}
		if ( ! $post || 'vcm_memorial' !== $post->post_type || (int) $post->post_author !== $user_id ) {
			return new WP_Error( 'memorial_forbidden', 'این صفحه متعلق به حساب شما نیست.', array( 'status' => 403 ) );
		}
		$files = $request->get_file_params();
		$allowed = array( 'portrait', 'gravestone' );
		$uploaded = array();
		$settings = wp_parse_args( get_option( 'vcmmp_settings', array() ), array( 'fee_mode' => 'free' ) );
		$image_package = (string) get_post_meta( $id, '_vcmmp_image_package', true );
		$payment_status = (string) get_post_meta( $id, '_vcmmp_payment_status', true );
		$may_upload = 'free' === ( $settings['fee_mode'] ?? 'free' ) || ( 'paid' === $image_package && 'paid' === $payment_status );
		if ( ! $may_upload && ( ! empty( $files['portrait']['name'] ) || ! empty( $files['gravestone']['name'] ) ) ) {
			return new WP_Error( 'image_package_required', 'بارگذاری تصویر برای این صفحه پس از تأیید پرداخت بسته تصویری فعال می‌شود.', array( 'status' => 402 ) );
		}
		foreach ( $allowed as $field ) {
			if ( empty( $files[$field] ) || empty( $files[$field]['name'] ) ) { continue; }
			$file = $files[$field];
			if ( ! empty( $file['error'] ) || empty( $file['tmp_name'] ) || ! is_file( $file['tmp_name'] ) ) {
				return new WP_Error( 'upload_error', 'بارگذاری تصویر با خطا روبه‌رو شد.', array( 'status' => 400 ) );
			}
			if ( empty( $file['size'] ) || (int) $file['size'] > 512000 ) {
				return new WP_Error( 'image_size', 'حجم هر تصویر باید حداکثر ۵۰۰ کیلوبایت باشد.', array( 'status' => 400 ) );
			}
			$image_info = @getimagesize( $file['tmp_name'] );
			$checked = wp_check_filetype_and_ext( $file['tmp_name'], $file['name'] );
			$extensions = array( 'image/jpeg' => array( 'jpg', 'jpeg' ), 'image/png' => array( 'png' ), 'image/webp' => array( 'webp' ) );
			$extension = strtolower( pathinfo( (string) $file['name'], PATHINFO_EXTENSION ) );
			if ( ! $image_info || empty( $image_info['mime'] ) || empty( $checked['type'] ) || ! isset( $extensions[$image_info['mime']] ) || ! in_array( $extension, $extensions[$image_info['mime']], true ) ) {
				return new WP_Error( 'image_type', 'فقط تصویرهای معتبر JPG، PNG یا WEBP مجاز هستند.', array( 'status' => 400 ) );
			}
			$min_w = absint( $settings['image_min_width'] ?? 0 );
			$min_h = absint( $settings['image_min_height'] ?? 0 );
			if ( ( $min_w && (int) $image_info[0] < $min_w ) || ( $min_h && (int) $image_info[1] < $min_h ) ) {
				return new WP_Error( 'image_dimensions', 'ابعاد تصویر از حداقل اندازه تعیین‌شده کوچک‌تر است.', array( 'status' => 400 ) );
			}
		}
		require_once ABSPATH . 'wp-admin/includes/file.php';
		require_once ABSPATH . 'wp-admin/includes/media.php';
		require_once ABSPATH . 'wp-admin/includes/image.php';
		foreach ( $allowed as $field ) {
			if ( empty( $files[$field] ) || empty( $files[$field]['name'] ) ) { continue; }
			// The REST request keeps multipart files in its own parameter bag; media_handle_upload reads $_FILES.
			$previous_file = isset( $_FILES[$field] ) ? $_FILES[$field] : null;
			$_FILES[$field] = $files[$field];
			$attachment_id = media_handle_upload( $field, $id, array(), array( 'test_form' => false ) );
			if ( null === $previous_file ) { unset( $_FILES[$field] ); } else { $_FILES[$field] = $previous_file; }
			if ( is_wp_error( $attachment_id ) ) { return $attachment_id; }
			if ( 'portrait' === $field ) {
				set_post_thumbnail( $id, $attachment_id );
			} else {
				update_post_meta( $id, '_vcmmp_gravestone_id', (int) $attachment_id );
			}
			$owned = get_post_meta( $id, '_vcmmp_owned_attachments', true );
			if ( ! is_array( $owned ) ) { $owned = array(); }
			$owned[] = (int) $attachment_id;
			update_post_meta( $id, '_vcmmp_owned_attachments', array_values( array_unique( array_map( 'absint', $owned ) ) ) );
			$uploaded[$field] = wp_get_attachment_image_url( $attachment_id, 'large' );
		}
		return rest_ensure_response( array( 'ok' => true, 'uploaded' => $uploaded, 'message' => 'تصاویر صفحه یادبود بارگذاری شدند.' ) );
	}

	/** List only the authenticated member's own memorial pages. */
	public static function member_memorials( WP_REST_Request $request ) {
		$query = new WP_Query( array(
			'post_type' => 'vcm_memorial',
			'post_status' => array( 'publish', 'draft', 'pending' ),
			'author' => get_current_user_id(),
			'posts_per_page' => 100,
			'orderby' => 'date',
			'order' => 'DESC',
		) );
		$items = array();
		foreach ( $query->posts as $post ) {
			$image = get_the_post_thumbnail_url( $post, 'medium' );
			$items[] = array(
				'id' => (int) $post->ID,
				'title' => get_the_title( $post ),
				'url' => 'publish' === $post->post_status ? get_permalink( $post ) : '',
				'image' => $image ? $image : '',
				'status' => $post->post_status,
				'payment_status' => (string) get_post_meta( $post->ID, '_vcmmp_payment_status', true ),
				'payment_method' => (string) get_post_meta( $post->ID, '_vcmmp_payment_method', true ),
				'fee_amount' => absint( get_post_meta( $post->ID, '_vcmmp_fee_amount', true ) ),
				'date' => get_post_time( DATE_W3C, true, $post ),
			);
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $items, 'count' => count( $items ) ) );
	}

	/** Delete a member-owned memorial and its plugin-owned related records and attachments. */
	public static function delete_member_memorial( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		$user = wp_get_current_user();
		$post = get_post( $id );
		if ( ! $user->exists() || ! in_array( 'vcm_member', (array) $user->roles, true ) || ! $post || 'vcm_memorial' !== $post->post_type || (int) $post->post_author !== (int) $user->ID ) {
			return new WP_Error( 'memorial_delete_forbidden', 'این صفحه متعلق به حساب شما نیست یا اجازه حذف آن را ندارید.', array( 'status' => 403 ) );
		}
		$attachment_ids = array_merge(
			array( absint( get_post_thumbnail_id( $id ) ), absint( get_post_meta( $id, '_vcmmp_gravestone_id', true ) ) ),
			array_map( 'absint', (array) get_post_meta( $id, '_vcmmp_owned_attachments', true ) )
		);
		foreach ( array_unique( array_filter( $attachment_ids ) ) as $attachment_id ) {
			if ( 'attachment' !== get_post_type( $attachment_id ) || (int) get_post_field( 'post_parent', $attachment_id ) !== $id ) { continue; }
			$used_elsewhere = get_posts( array(
				'post_type' => 'any', 'post_status' => 'any', 'posts_per_page' => 1, 'fields' => 'ids',
				'post__not_in' => array( $id ),
				'meta_query' => array( 'relation' => 'OR', array( 'key' => '_thumbnail_id', 'value' => $attachment_id ), array( 'key' => '_vcmmp_gravestone_id', 'value' => $attachment_id ) ),
			) );
			$url = wp_get_attachment_url( $attachment_id );
			$content_refs = $url ? get_posts( array( 'post_type' => 'any', 'post_status' => 'any', 'posts_per_page' => 1, 'fields' => 'ids', 'post__not_in' => array( $id ), 's' => $url ) ) : array();
			if ( ! $used_elsewhere && ! $content_refs ) { wp_delete_attachment( $attachment_id, true ); }
		}
		$order_id = absint( get_post_meta( $id, '_vcmmp_order_id', true ) );
		if ( $order_id && function_exists( 'wc_get_order' ) ) {
			$order = wc_get_order( $order_id );
			if ( $order ) { $order->delete_meta_data( '_vcmmp_memorial_id' ); $order->delete_meta_data( '_vcmmp_memorial_owner' ); $order->save(); }
		}
		$related_types = array(
			'vcm_memorial_note' => '_vcmmp_memorial_id',
			'vcmmp_payreq' => '_vcmmp_memorial_id',
			'vcmmp_collab_req' => '_vcmmp_request_memorial',
		);
		foreach ( $related_types as $type => $meta_key ) {
			$related = get_posts( array( 'post_type' => $type, 'post_status' => 'any', 'numberposts' => -1, 'fields' => 'ids', 'meta_key' => $meta_key, 'meta_value' => $id ) );
			foreach ( $related as $related_id ) { wp_delete_post( $related_id, true ); }
		}
		$deleted = wp_delete_post( $id, true );
		if ( ! $deleted ) { return new WP_Error( 'memorial_delete_failed', 'حذف صفحه یادبود انجام نشد.', array( 'status' => 500 ) ); }
		return rest_ensure_response( array( 'ok' => true, 'message' => 'صفحه یادبود و اطلاعات وابسته آن حذف شد.' ) );
	}

	/** Return editable data for a memorial owned by the authenticated member. */
	public static function member_memorial_detail( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		$post = get_post( $id );
		$user = wp_get_current_user();
		if ( ! $user->exists() || ! in_array( 'vcm_member', (array) $user->roles, true ) || ! $post || 'vcm_memorial' !== $post->post_type || (int) $post->post_author !== (int) $user->ID ) {
			return new WP_Error( 'memorial_forbidden', 'این صفحه متعلق به حساب شما نیست.', array( 'status' => 403 ) );
		}
		$settings = get_option( 'vcmmp_settings', array() );
		$fields = array();
		$labels = array();
		foreach ( (array) ( $settings['fields'] ?? array() ) as $field ) {
			if ( ! is_array( $field ) || empty( $field['key'] ) || empty( $field['label'] ) ) { continue; }
			$key = sanitize_key( $field['key'] );
			$fields[$key] = (string) get_post_meta( $id, '_vcmmp_custom_' . $key, true );
			$labels[$key] = sanitize_text_field( $field['label'] );
		}
		return rest_ensure_response( array(
			'ok' => true,
			'id' => $id,
			'title' => get_the_title( $post ),
			'title_prefix' => (string) get_post_meta( $id, '_vcmmp_title_prefix', true ),
			'fields' => $fields,
			'field_labels' => $labels,
			'burial_lat' => (string) get_post_meta( $id, '_vcmmp_burial_lat', true ),
			'burial_lng' => (string) get_post_meta( $id, '_vcmmp_burial_lng', true ),
			'portrait' => get_the_post_thumbnail_url( $post, 'large' ) ?: '',
			'gravestone' => ( absint( get_post_meta( $id, '_vcmmp_gravestone_id', true ) ) ? wp_get_attachment_image_url( absint( get_post_meta( $id, '_vcmmp_gravestone_id', true ) ), 'large' ) : '' ),
			'status' => $post->post_status,
			'payment_status' => (string) get_post_meta( $id, '_vcmmp_payment_status', true ),
			'image_package' => (string) get_post_meta( $id, '_vcmmp_image_package', true ),
			'payment_method' => (string) get_post_meta( $id, '_vcmmp_payment_method', true ),
		) );
	}

	/** Save a member-owned memorial using the plugin's configured fields and fee mode. */
	private static function normalize_duplicate_value( $value ) {
		$value = (string) $value;
		$value = strtr( $value, array( '۰'=>'0','۱'=>'1','۲'=>'2','۳'=>'3','۴'=>'4','۵'=>'5','۶'=>'6','۷'=>'7','۸'=>'8','۹'=>'9','٠'=>'0','١'=>'1','٢'=>'2','٣'=>'3','٤'=>'4','٥'=>'5','٦'=>'6','٧'=>'7','٨'=>'8','٩'=>'9' ) );
		$value = preg_replace( '/[\\x{200c}\\x{200d}\\x{feff}]/u', '', $value );
		$value = function_exists( 'mb_strtolower' ) ? mb_strtolower( $value, 'UTF-8' ) : strtolower( $value );
		$value = preg_replace( '/[^\\p{L}\\p{N}]+/u', '', $value );
		return trim( (string) $value );
	}

	public static function save_member_memorial( WP_REST_Request $request ) {
		$user_id = get_current_user_id();
		if ( ! $user_id || ! in_array( 'vcm_member', (array) wp_get_current_user()->roles, true ) ) {
			return new WP_Error( 'member_only', 'این عملیات فقط برای اعضای آرامستان مجاز است.', array( 'status' => 403 ) );
		}
		if ( ! post_type_exists( 'vcm_memorial' ) || ! class_exists( 'VCM_Memorial_Pages_Pro' ) ) {
			return new WP_Error( 'memorial_plugin_unavailable', 'افزونه ساخت صفحات یادبود فعال نیست.', array( 'status' => 503 ) );
		}
		$settings = wp_parse_args( get_option( 'vcmmp_settings', array() ), array( 'fee_mode' => 'free', 'fields' => array(), 'image_package_fee' => 200000 ) );
		$paid_mode = 'paid' === ( $settings['fee_mode'] ?? 'free' );
		$image_package = sanitize_key( (string) $request->get_param( 'image_package' ) );
		if ( ! in_array( $image_package, array( 'free', 'paid' ), true ) ) { $image_package = 'free'; }
		$payment_required = $paid_mode && ! absint( $request->get_param( 'id' ) ) && 'paid' === $image_package;
		$payment_method = sanitize_key( (string) $request->get_param( 'payment_method' ) );
		$card_payment_ok = ! empty( $settings['payment_card_enabled'] ) && ! empty( $settings['payment_card'] );
		$online_payment_ok = ! empty( $settings['payment_online_enabled'] ) && class_exists( 'WooCommerce' );
		if ( $payment_required && ( ( 'card' === $payment_method && ! $card_payment_ok ) || ( 'online' === $payment_method && ! $online_payment_ok ) || ! in_array( $payment_method, array( 'card', 'online' ), true ) ) ) {
			return new WP_Error( 'payment_flow_required', 'روش پرداخت انتخاب‌شده فعال نیست. لطفاً با مدیر سایت تماس بگیرید.', array( 'status' => 402 ) );
		}
		$id = absint( $request->get_param( 'id' ) );
		if ( $id ) {
			$existing = get_post( $id );
			if ( ! $existing || 'vcm_memorial' !== $existing->post_type || (int) $existing->post_author !== $user_id ) {
				return new WP_Error( 'memorial_forbidden', 'این صفحه متعلق به حساب شما نیست.', array( 'status' => 403 ) );
			}
			$payment = (string) get_post_meta( $id, '_vcmmp_payment_status', true );
			if ( $payment && 'paid' !== $payment ) {
				return new WP_Error( 'payment_pending', 'تا تعیین تکلیف پرداخت، ویرایش این صفحه امکان‌پذیر نیست.', array( 'status' => 409 ) );
			}
		}
		$name = sanitize_text_field( (string) $request->get_param( 'full_name' ) );
		if ( '' === $name ) {
			return new WP_Error( 'name_required', 'نام متوفی الزامی است.', array( 'status' => 400 ) );
		}
		$allowed_fields = array();
		foreach ( (array) ( $settings['fields'] ?? array() ) as $field ) {
			if ( ! is_array( $field ) ) { continue; }
			$key = sanitize_key( $field['key'] ?? '' );
			$label = sanitize_text_field( $field['label'] ?? '' );
			if ( '' !== $key && '' !== $label && ! in_array( $key, array( 'full_name', 'portrait', 'owner' ), true ) ) {
				$type = in_array( $field['type'] ?? 'text', array( 'text', 'date', 'textarea', 'number' ), true ) ? $field['type'] : 'text';
				$allowed_fields[$key] = array( 'label' => $label, 'required' => ! empty( $field['required'] ), 'type' => $type );
			}
		}
		$input_fields = $request->get_param( 'custom_fields' );
		$input_fields = is_array( $input_fields ) ? $input_fields : array();
		foreach ( $allowed_fields as $key => $field ) {
			$raw_value = (string) ( $input_fields[$key] ?? '' );
			if ( 'number' === $field['type'] ) {
				$raw_value = strtr( $raw_value, array( '۰'=>'0','۱'=>'1','۲'=>'2','۳'=>'3','۴'=>'4','۵'=>'5','۶'=>'6','۷'=>'7','۸'=>'8','۹'=>'9','٠'=>'0','١'=>'1','٢'=>'2','٣'=>'3','٤'=>'4','٥'=>'5','٦'=>'6','٧'=>'7','٨'=>'8','٩'=>'9' ) );
				$value = is_numeric( $raw_value ) ? (string) $raw_value : '';
			} else {
				$value = sanitize_textarea_field( $raw_value );
			}
			if ( $field['required'] && '' === trim( $value ) ) {
				return new WP_Error( 'required_field', sprintf( 'تکمیل فیلد «%s» الزامی است.', $field['label'] ), array( 'status' => 400 ) );
			}
			$input_fields[$key] = $value;
		}
		$prefix = sanitize_text_field( (string) $request->get_param( 'title_prefix' ) );
		$titles = (array) ( $settings['memorial_titles'] ?? array( 'مرحوم', 'مرحومه', 'شهید', 'شادروان' ) );
		if ( '' !== $prefix && ! in_array( $prefix, $titles, true ) ) { $prefix = ''; }
		$data = array(
			'post_type' => 'vcm_memorial',
			'post_title' => $name,
			'post_status' => $id ? get_post_status( $id ) : ( $payment_required ? 'draft' : 'publish' ),
			'post_author' => $user_id,
		);
		if ( $id ) { $data['ID'] = $id; }
		else {
			$needle = self::normalize_duplicate_value( $name );
			$candidates = get_posts( array( 'post_type' => 'vcm_memorial', 'post_status' => 'publish', 'numberposts' => 100, 's' => $name, 'orderby' => 'date', 'order' => 'DESC' ) );
			foreach ( $candidates as $candidate ) {
				$candidate_id = (int) $candidate->ID;
				if ( $needle !== self::normalize_duplicate_value( $candidate->post_title ) ) { continue; }
				$matches = 0;
				foreach ( $allowed_fields as $key => $field ) {
					if ( in_array( $key, array( 'bio', 'burial', 'burial_place', 'location', 'description' ), true ) || 'textarea' === $field['type'] ) { continue; }
					$new_value = self::normalize_duplicate_value( $input_fields[$key] ?? '' );
					$old_value = self::normalize_duplicate_value( get_post_meta( $candidate_id, '_vcmmp_custom_' . $key, true ) );
					if ( '' !== $new_value && '' !== $old_value && $new_value === $old_value ) { ++$matches; }
				}
				if ( $matches >= 2 ) {
					return new WP_Error( 'possible_duplicate', 'صفحه‌ای با مشخصات مشابه قبلاً ثبت شده است. برای جلوگیری از ثبت تکراری، صفحه موجود را بررسی کنید.', array(
						'status' => 409, 'duplicate' => 1, 'memorial_id' => $candidate_id,
						'title' => get_the_title( $candidate_id ), 'url' => get_permalink( $candidate_id ),
						'can_request' => ( $user_id !== (int) $candidate->post_author && ! self::member_can_manage_memorial( $candidate_id, $user_id ) ),
					) );
				}
			}
		}
		$saved = wp_insert_post( $data, true );
		if ( is_wp_error( $saved ) ) { return $saved; }
		if ( ! $id ) {
			update_post_meta( $saved, '_vcmmp_condolence_seen', 0 );
			update_post_meta( $saved, '_vcmmp_image_package', $payment_required ? 'paid' : 'free' );
			if ( $payment_required ) {
				$pay_amount = absint( $settings['image_package_fee'] ?? 200000 );
				update_post_meta( $saved, '_vcmmp_payment_status', 'unpaid' );
				update_post_meta( $saved, '_vcmmp_fee_amount', $pay_amount );
				update_post_meta( $saved, '_vcmmp_payment_method', $payment_method );
				if ( 'online' === $payment_method && class_exists( 'WooCommerce' ) ) {
					$order = wc_create_order( array( 'customer_id' => (int) $user_id ) );
					if ( is_wp_error( $order ) ) { wp_delete_post( $saved, true ); return new WP_Error( 'checkout_order_failed', 'ایجاد سفارش پرداخت ممکن نشد: ' . $order->get_error_message(), array( 'status' => 500 ) ); }
					$order_amount = ( function_exists( 'get_woocommerce_currency' ) && 'IRR' === get_woocommerce_currency() ) ? ( (float) $pay_amount * 10 ) : (float) $pay_amount;
					$fee = new WC_Order_Item_Fee();
					$fee->set_name( 'هزینه فعال‌سازی تصاویر یادبود: ' . get_the_title( $saved ) );
					$fee->set_amount( $order_amount );
					$fee->set_total( $order_amount );
					if ( method_exists( $fee, 'set_tax_status' ) ) { $fee->set_tax_status( 'none' ); }
					$order->add_item( $fee );
					$order->update_meta_data( '_vcmmp_memorial_id', $saved );
					$order->update_meta_data( '_vcmmp_memorial_owner', (int) $user_id );
					$order->calculate_totals();
					$order->save();
					update_post_meta( $saved, '_vcmmp_order_id', $order->get_id() );
					$checkout_url = $order->get_checkout_payment_url();
				}
			}
		}
		update_post_meta( $saved, '_vcmmp_title_prefix', $prefix );
		foreach ( $allowed_fields as $key => $field ) {
			update_post_meta( $saved, '_vcmmp_custom_' . $key, (string) ( $input_fields[$key] ?? '' ) );
		}
		$lat = (string) $request->get_param( 'burial_lat' );
		$lng = (string) $request->get_param( 'burial_lng' );
		if ( '' !== $lat && is_numeric( $lat ) && abs( (float) $lat ) <= 90 ) { update_post_meta( $saved, '_vcmmp_burial_lat', (string) (float) $lat ); }
		if ( '' !== $lng && is_numeric( $lng ) && abs( (float) $lng ) <= 180 ) { update_post_meta( $saved, '_vcmmp_burial_lng', (string) (float) $lng ); }
		return rest_ensure_response( array( 'ok' => true, 'id' => (int) $saved, 'status' => get_post_status( $saved ), 'url' => 'publish' === get_post_status( $saved ) ? get_permalink( $saved ) : '', 'requires_payment' => $payment_required, 'fee_amount' => $payment_required ? absint( $settings['image_package_fee'] ?? 200000 ) : 0, 'payment_card' => $payment_required && 'card' === $payment_method ? (string) $settings['payment_card'] : '', 'payment_owner' => $payment_required && 'card' === $payment_method ? (string) ( $settings['payment_owner'] ?? '' ) : '', 'checkout_url' => ! empty( $checkout_url ) ? esc_url_raw( $checkout_url ) : '', 'payment_method' => $payment_required ? $payment_method : '', 'message' => $payment_required && 'online' === $payment_method ? 'صفحه ثبت شد؛ برای تکمیل پرداخت به درگاه منتقل می‌شوید.' : ( $payment_required ? 'صفحه به‌صورت پیش‌نویس ثبت شد؛ اطلاعات کارت‌به‌کارت را ارسال کنید.' : ( $id ? 'اطلاعات صفحه ذخیره شد.' : 'صفحه یادبود ثبت شد.' ) ) ) );
	}

	public static function current_member( WP_REST_Request $request ) {
		$user = wp_get_current_user();
		return rest_ensure_response( array( 'ok' => true, 'user' => self::member_payload( $user ) ) );
	}

	public static function logout_member( WP_REST_Request $request ) {
		$user_id = get_current_user_id();
		delete_user_meta( $user_id, '_yhm_mobile_token_hash' );
		delete_user_meta( $user_id, '_yhm_mobile_token_expires' );
		return rest_ensure_response( array( 'ok' => true, 'message' => 'از حساب خارج شدید.' ) );
	}

	private static function member_payload( $user ) {
		return array(
			'id' => (int) $user->ID,
			'username' => $user->user_login,
			'name' => $user->display_name,
			'email' => $user->user_email,
			'phone' => (string) get_user_meta( $user->ID, 'vcm_phone', true ),
			'avatar' => (string) get_avatar_url( $user->ID ),
		);
	}

	/** Change a member password using the VCM portal's current-password rules. */
	public static function change_member_password( WP_REST_Request $request ) {
		$user = wp_get_current_user();
		if ( ! $user->exists() || ! in_array( 'vcm_member', (array) $user->roles, true ) ) {
			return new WP_Error( 'member_only', 'این بخش فقط برای اعضای آرامستان مجاز است.', array( 'status' => 403 ) );
		}
		$current = (string) $request->get_param( 'current_password' );
		$new = (string) $request->get_param( 'new_password' );
		$confirm = (string) $request->get_param( 'confirm_password' );
		if ( ! wp_check_password( $current, $user->user_pass, $user->ID ) ) {
			return new WP_Error( 'wrong_current_password', 'رمز عبور فعلی صحیح نیست.', array( 'status' => 400 ) );
		}
		if ( strlen( $new ) < 8 ) {
			return new WP_Error( 'weak_password', 'رمز عبور جدید باید حداقل ۸ نویسه باشد.', array( 'status' => 400 ) );
		}
		if ( $new !== $confirm ) {
			return new WP_Error( 'password_mismatch', 'تکرار رمز عبور با رمز جدید مطابقت ندارد.', array( 'status' => 400 ) );
		}
		wp_set_password( $new, $user->ID );
		delete_user_meta( $user->ID, '_yhm_mobile_token_hash' );
		delete_user_meta( $user->ID, '_yhm_mobile_token_expires' );
		return rest_ensure_response( array( 'ok' => true, 'message' => 'رمز عبور تغییر کرد. لطفاً دوباره وارد حساب شوید.' ) );
	}

	/** Update the same profile fields exposed by the VCM member portal. */
	public static function update_member_profile( WP_REST_Request $request ) {
		$user = wp_get_current_user();
		if ( ! $user->exists() || ! in_array( 'vcm_member', (array) $user->roles, true ) ) {
			return new WP_Error( 'member_only', 'این بخش فقط برای اعضای آرامستان مجاز است.', array( 'status' => 403 ) );
		}
		$name = sanitize_text_field( (string) $request->get_param( 'display_name' ) );
		$email = sanitize_email( (string) $request->get_param( 'email' ) );
		$phone = sanitize_text_field( (string) $request->get_param( 'phone' ) );
		if ( '' === $name || ( '' !== $email && ! is_email( $email ) ) ) {
			return new WP_Error( 'invalid_profile', 'نام نمایشی و در صورت وارد کردن، ایمیل معتبر لازم است.', array( 'status' => 400 ) );
		}
		if ( '' !== $email ) {
			$existing = get_user_by( 'email', $email );
			if ( $existing && (int) $existing->ID !== (int) $user->ID ) {
				return new WP_Error( 'email_exists', 'این ایمیل برای حساب دیگری ثبت شده است.', array( 'status' => 409 ) );
			}
		}
		$profile_data = array( 'ID' => $user->ID, 'display_name' => $name );
		if ( '' !== $email ) { $profile_data['user_email'] = $email; }
		$updated = wp_update_user( $profile_data );
		if ( is_wp_error( $updated ) ) {
			return new WP_Error( 'profile_update_failed', 'ذخیره اطلاعات حساب انجام نشد.', array( 'status' => 500 ) );
		}
		update_user_meta( $user->ID, 'vcm_phone', $phone );
		return rest_ensure_response( array( 'ok' => true, 'user' => self::member_payload( get_user_by( 'id', $user->ID ) ), 'message' => 'اطلاعات حساب ذخیره شد.' ) );
	}

	private static function background_music_data() {
		$options = wp_parse_args( get_option( 'vcm_bgm_options', array() ), array( 'enabled' => 1, 'audio_id' => 0, 'volume' => 25, 'button_text' => 'موسیقی یاد هرمز' ) );
		$audio_id = absint( get_option( 'vcm_bgm_audio_id', 0 ) );
		if ( ! $audio_id ) { $audio_id = absint( $options['audio_id'] ?? 0 ); }
		$url = $audio_id ? wp_get_attachment_url( $audio_id ) : '';
		return array(
			'enabled' => ! empty( $options['enabled'] ) && ! empty( $url ),
			'url' => $url ? esc_url_raw( $url ) : '',
			'volume' => max( 0, min( 100, absint( $options['volume'] ?? 25 ) ) ),
			'label' => sanitize_text_field( $options['button_text'] ?? 'موسیقی یاد هرمز' ),
		);
	}

	private static function record_mobile_visit() {
		global $wpdb;
		$table = $wpdb->prefix . 'vcm_live_stats';
		$exists = $wpdb->get_var( $wpdb->prepare( 'SHOW TABLES LIKE %s', $wpdb->esc_like( $table ) ) );
		if ( $exists !== $table ) { return; }
		$ua = isset( $_SERVER['HTTP_USER_AGENT'] ) ? sanitize_text_field( wp_unslash( $_SERVER['HTTP_USER_AGENT'] ) ) : '';
		if ( $ua && preg_match( '/bot|crawl|spider|slurp|facebookexternalhit|preview/i', $ua ) ) { return; }
		$ip = isset( $_SERVER['REMOTE_ADDR'] ) ? sanitize_text_field( wp_unslash( $_SERVER['REMOTE_ADDR'] ) ) : '';
		if ( ! $ip ) { return; }
		$identity = 'guest:' . $ip . '|' . $ua;
		$hash = hash_hmac( 'sha256', $identity, wp_salt( 'auth' ) );
		$wpdb->query( $wpdb->prepare(
			"INSERT INTO {$table} (visitor_hash, visit_date, last_seen) VALUES (%s,%s,%s) ON DUPLICATE KEY UPDATE last_seen = VALUES(last_seen)",
			$hash, current_time( 'Y-m-d' ), gmdate( 'Y-m-d H:i:s' )
		) );
	}

	private static function live_stats_data() {
		self::record_mobile_visit();
		global $wpdb;
		$users = (int) ( count_users()['total_users'] ?? 0 );
		$count = wp_count_posts( 'vcm_memorial' );
		$memorials = $count && isset( $count->publish ) ? (int) $count->publish : 0;
		$visitors = 0;
		$online = 0;
		$table = $wpdb->prefix . 'vcm_live_stats';
		$exists = $wpdb->get_var( $wpdb->prepare( 'SHOW TABLES LIKE %s', $wpdb->esc_like( $table ) ) );
		if ( $exists === $table ) {
			$today = current_time( 'Y-m-d' );
			$visitors = (int) $wpdb->get_var( $wpdb->prepare( "SELECT COUNT(*) FROM {$table} WHERE visit_date = %s", $today ) );
			$online_since = gmdate( 'Y-m-d H:i:s', time() - 5 * MINUTE_IN_SECONDS );
			$online = (int) $wpdb->get_var( $wpdb->prepare( "SELECT COUNT(DISTINCT visitor_hash) FROM {$table} WHERE last_seen >= %s", $online_since ) );
		}
		return array( 'enabled' => class_exists( 'VCM_Live_Stats' ), 'users' => $users, 'memorials' => $memorials, 'visitors' => $visitors, 'online' => $online );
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
		if ( '' === $hero_image && function_exists( 'get_template_directory_uri' ) ) {
			$hero_image = get_template_directory_uri() . '/assets/images/memorial-hero.png';
		}
		$logo_id = absint( get_theme_mod( 'custom_logo', 0 ) );
		$logo_url = $logo_id ? wp_get_attachment_image_url( $logo_id, 'full' ) : '';

		$category = get_category_by_slug( 'advertisements' );
		if ( ! $category ) {
			$category = get_category_by_slug( 'tablighat' );
		}
		$announcement_category = get_category_by_slug( 'announcement' );
		$excluded_article_categories = array_filter( array(
			$announcement_category ? (int) $announcement_category->term_id : 0,
			$category ? (int) $category->term_id : 0,
		) );

		$articles_query = new WP_Query(
			array(
				'post_type'           => 'post',
				'post_status'         => 'publish',
				'posts_per_page'      => $article_limit,
				'category__not_in'    => $excluded_article_categories,
				'ignore_sticky_posts' => true,
			)
		);
		$articles = self::serialize_posts( $articles_query->posts );

		$mobile_menu_settings = get_option( 'hmbm_settings', array() );
		$mobile_menu_items = array();
		foreach ( (array) ( $mobile_menu_settings['items'] ?? array() ) as $menu_item ) {
			if ( ! is_array( $menu_item ) || empty( $menu_item['label'] ) || empty( $menu_item['url'] ) ) { continue; }
			$mobile_menu_items[] = array(
				'label' => sanitize_text_field( $menu_item['label'] ),
				'icon' => sanitize_text_field( $menu_item['icon'] ?? '•' ),
				'url' => esc_url_raw( $menu_item['url'] ),
			);
		}

		$navigation = array();
		$locations = get_nav_menu_locations();
		$menu_id = absint( $locations['primary'] ?? 0 );
		if ( $menu_id ) {
			$menu_items = wp_get_nav_menu_items( $menu_id );
			foreach ( (array) $menu_items as $menu_item ) {
				$navigation[] = array(
					'title' => sanitize_text_field( $menu_item->title ),
					'url' => esc_url_raw( $menu_item->url ),
					'parent' => absint( $menu_item->menu_item_parent ),
					'object' => sanitize_key( $menu_item->object ),
					'object_id' => absint( $menu_item->object_id ),
				);
			}
		}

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
				'section_texts' => array( 'people' => 'شهدا، هنرمندان، فرهنگیان و بزرگان رامهرمز؛ یاد و نام کسانی که بخشی از هویت شهر ما هستند.' ),
				'music' => self::background_music_data(),
				'stats' => self::live_stats_data(),
				'branding' => array(
					'name' => self::theme_value( 'yg_brand', get_bloginfo( 'name' ) ),
					'tagline' => self::theme_value( 'yg_tagline', get_bloginfo( 'description' ) ),
					'logo' => $logo_url ? $logo_url : '',
				),
				'search' => array(
					'title' => self::theme_value( 'yg_search_title', 'جستجوی متوفیان' ),
					'text' => self::theme_value( 'yg_search_text', 'برای یافتن صفحه یادبود، مشخصات موردنظر را وارد کنید' ),
				),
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
				'navigation' => $navigation,
				'mobile_menu' => array( 'enabled' => ! empty( $mobile_menu_settings['enabled'] ), 'items' => $mobile_menu_items ),
				'footer' => array(
					'brand_visible' => self::theme_flag( 'yg_show_footer_brand', true ),
					'about' => self::theme_value( 'yg_footer_about', 'یاد و نام عزیزانمان در دل‌ها زنده و جاودان است.' ),
					'contact_visible' => self::theme_flag( 'yg_show_footer_contact', true ),
					'phone' => self::theme_value( 'yg_footer_phone', '' ),
					'address' => self::theme_value( 'yg_footer_address', '' ),
					'links_visible' => self::theme_flag( 'yg_show_footer_links', true ),
					'copyright' => self::theme_value( 'yg_footer_copyright', '' ),
					'social' => array(
						'telegram' => self::theme_value( 'yg_social_telegram', '' ),
						'instagram' => self::theme_value( 'yg_social_instagram', '' ),
						'bale' => self::theme_value( 'yg_social_bale', '' ),
						'eitaa' => self::theme_value( 'yg_social_eitaa', '' ),
						'whatsapp' => self::theme_value( 'yg_social_whatsapp', '' ),
					),
				),
				'links' => array(
					'memorials' => get_post_type_archive_link( 'vcm_memorial' ) ?: home_url( '/' ),
					'people' => home_url( '/chehreha/' ),
					'announcements' => ( get_category_by_slug( 'announcement' ) ? get_category_link( get_category_by_slug( 'announcement' )->term_id ) : home_url( '/' ) ),
					'advertisements' => $category ? get_category_link( $category->term_id ) : home_url( '/' ),
					'articles' => ( get_option( 'page_for_posts' ) ? get_permalink( (int) get_option( 'page_for_posts' ) ) : home_url( '/' ) ),
					'member_panel' => self::portal_url(),
					'contact_phone' => self::theme_value( 'yg_footer_phone', '' ),
				),
			)
		);
	}

	/** Submit a card-transfer tracking reference into the original plugin payment queue. */
	public static function resume_memorial_checkout( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		$post = get_post( $id );
		if ( ! $post || 'vcm_memorial' !== $post->post_type || (int) $post->post_author !== get_current_user_id() ) {
			return new WP_Error( 'checkout_forbidden', 'این صفحه متعلق به حساب شما نیست.', array( 'status' => 403 ) );
		}
		if ( 'online' !== get_post_meta( $id, '_vcmmp_payment_method', true ) || 'unpaid' !== get_post_meta( $id, '_vcmmp_payment_status', true ) || ! function_exists( 'wc_get_order' ) ) {
			return new WP_Error( 'checkout_unavailable', 'پرداخت آنلاین برای این صفحه در دسترس نیست.', array( 'status' => 409 ) );
		}
		$order_id = absint( get_post_meta( $id, '_vcmmp_order_id', true ) );
		$order = $order_id ? wc_get_order( $order_id ) : false;
		if ( ! $order ) { return new WP_Error( 'checkout_order_missing', 'سفارش پرداخت پیدا نشد.', array( 'status' => 404 ) ); }
		return rest_ensure_response( array( 'ok' => true, 'checkout_url' => esc_url_raw( $order->get_checkout_payment_url() ) ) );
	}

	public static function submit_member_transfer( WP_REST_Request $request ) {
		$id = absint( $request->get_param( 'id' ) );
		$post = get_post( $id );
		$user_id = get_current_user_id();
		if ( ! $post || 'vcm_memorial' !== $post->post_type || (int) $post->post_author !== $user_id ) {
			return new WP_Error( 'memorial_forbidden', 'این صفحه متعلق به حساب شما نیست.', array( 'status' => 403 ) );
		}
		if ( 'card' !== get_post_meta( $id, '_vcmmp_payment_method', true ) ) {
			return new WP_Error( 'invalid_payment_method', 'روش پرداخت این صفحه کارت‌به‌کارت نیست.', array( 'status' => 400 ) );
		}
		$status = (string) get_post_meta( $id, '_vcmmp_payment_status', true );
		if ( 'paid' === $status ) { return new WP_Error( 'already_paid', 'این پرداخت قبلاً تأیید شده است.', array( 'status' => 409 ) ); }
		if ( 'review' === $status ) { return rest_ensure_response( array( 'ok' => true, 'status' => 'review', 'message' => 'درخواست پرداخت شما قبلاً برای مدیر ارسال شده است.' ) ); }
		$tracking = sanitize_text_field( (string) $request->get_param( 'tracking' ) );
		if ( '' === $tracking ) { return new WP_Error( 'tracking_required', 'شماره پیگیری تراکنش الزامی است.', array( 'status' => 400 ) ); }
		$note = sanitize_textarea_field( (string) $request->get_param( 'transfer_note' ) );
		$amount = absint( get_post_meta( $id, '_vcmmp_fee_amount', true ) );
		$request_id = wp_insert_post( array( 'post_type' => 'vcmmp_payreq', 'post_status' => 'publish', 'post_title' => 'درخواست پرداخت: ' . get_the_title( $id ), 'post_author' => $user_id ), true );
		if ( is_wp_error( $request_id ) || ! $request_id ) { return new WP_Error( 'payment_request_failed', 'ثبت درخواست پرداخت انجام نشد.', array( 'status' => 500 ) ); }
		update_post_meta( $request_id, '_vcmmp_memorial_id', $id );
		update_post_meta( $request_id, '_vcmmp_owner_id', $user_id );
		update_post_meta( $request_id, '_vcmmp_request_status', 'pending' );
		update_post_meta( $request_id, '_vcmmp_transfer_tracking', $tracking );
		update_post_meta( $request_id, '_vcmmp_transfer_note', $note );
		update_post_meta( $request_id, '_vcmmp_fee_amount', $amount );
		update_post_meta( $request_id, '_vcmmp_submitted_at', current_time( 'mysql' ) );
		update_post_meta( $id, '_vcmmp_transfer_tracking', $tracking );
		update_post_meta( $id, '_vcmmp_transfer_note', $note );
		update_post_meta( $id, '_vcmmp_transfer_submitted_at', current_time( 'mysql' ) );
		update_post_meta( $id, '_vcmmp_payment_request_id', $request_id );
		update_post_meta( $id, '_vcmmp_payment_status', 'review' );
		return rest_ensure_response( array( 'ok' => true, 'status' => 'review', 'message' => 'اطلاعات پرداخت برای بررسی مدیر ارسال شد.' ) );
	}

	/** Public form schema for suggesting a notable person, matching the website's submission form. */
	public static function member_people_submissions( WP_REST_Request $request ) {
		$posts = get_posts( array( 'post_type' => 'vcmmp_person', 'post_status' => array( 'publish', 'pending', 'draft', 'private' ), 'numberposts' => 100, 'author' => get_current_user_id(), 'orderby' => 'date', 'order' => 'DESC' ) );
		$items = array();
		foreach ( $posts as $post ) {
			$terms = get_the_terms( $post, 'vcmmp_person_cat' );
			$category = $terms && ! is_wp_error( $terms ) ? $terms[0]->name : '';
			$items[] = array(
				'id' => (int) $post->ID,
				'title' => get_the_title( $post ),
				'status' => $post->post_status,
				'category' => sanitize_text_field( $category ),
				'url' => 'publish' === $post->post_status ? get_permalink( $post ) : '',
				'date' => get_post_time( DATE_W3C, true, $post ),
			);
		}
		return rest_ensure_response( array( 'ok' => true, 'items' => $items ) );
	}

	public static function people_form( WP_REST_Request $request ) {
		$settings = get_option( 'vcmmp_settings', array() );
		$fields = array();
		foreach ( (array) ( $settings['fields'] ?? array() ) as $field ) {
			if ( ! is_array( $field ) ) { continue; }
			$key = sanitize_key( $field['key'] ?? '' );
			$label = sanitize_text_field( $field['label'] ?? '' );
			$type = in_array( $field['type'] ?? 'text', array( 'text', 'date', 'textarea', 'number' ), true ) ? $field['type'] : 'text';
			if ( '' !== $key && '' !== $label && ! in_array( $key, array( 'full_name', 'portrait', 'owner' ), true ) ) {
				$fields[] = array( 'key' => $key, 'label' => $label, 'type' => $type, 'required' => ! empty( $field['required'] ) );
			}
		}
		$categories = array();
		$terms = get_terms( array( 'taxonomy' => 'vcmmp_person_cat', 'hide_empty' => false ) );
		if ( ! is_wp_error( $terms ) ) {
			foreach ( $terms as $term ) { $categories[] = array( 'id' => (int) $term->term_id, 'name' => $term->name ); }
		}
		return rest_ensure_response( array(
			'ok' => true,
			'categories' => $categories,
			'memorial_titles' => array_values( array_map( 'sanitize_text_field', (array) ( $settings['memorial_titles'] ?? array() ) ) ),
			'fields' => $fields,
		) );
	}

	private static function upload_person_submission_image( WP_REST_Request $request, $field, $post_id ) {
		$files = $request->get_file_params();
		if ( empty( $files[$field]['name'] ) ) { return 0; }
		$file = $files[$field];
		if ( ! empty( $file['error'] ) || (int) ( $file['size'] ?? 0 ) > 512000 ) {
			return new WP_Error( 'person_image_size', 'حجم تصویر بیشتر از ۵۰۰ کیلوبایت است یا فایل به‌درستی دریافت نشده است.', array( 'status' => 413 ) );
		}
		$image_info = @getimagesize( $file['tmp_name'] );
		$extension = strtolower( pathinfo( (string) $file['name'], PATHINFO_EXTENSION ) );
		$allowed = array( 'image/jpeg' => array( 'jpg', 'jpeg' ), 'image/png' => array( 'png' ), 'image/webp' => array( 'webp' ) );
		if ( ! $image_info || empty( $image_info['mime'] ) || ! isset( $allowed[$image_info['mime']] ) || ! in_array( $extension, $allowed[$image_info['mime']], true ) ) {
			return new WP_Error( 'person_image_format', 'فقط تصویر JPG، PNG یا WebP معتبر است.', array( 'status' => 400 ) );
		}
		$settings = get_option( 'vcmmp_settings', array() );
		$min_width = absint( $settings['image_min_width'] ?? 0 );
		$min_height = absint( $settings['image_min_height'] ?? 0 );
		if ( ( $min_width && (int) $image_info[0] < $min_width ) || ( $min_height && (int) $image_info[1] < $min_height ) ) {
			return new WP_Error( 'person_image_dimensions', 'ابعاد تصویر از حداقل اندازه تعیین‌شده توسط مدیر کوچک‌تر است.', array( 'status' => 400 ) );
		}
		$_FILES[$field] = $file;
		require_once ABSPATH . 'wp-admin/includes/file.php';
		require_once ABSPATH . 'wp-admin/includes/media.php';
		require_once ABSPATH . 'wp-admin/includes/image.php';
		$attachment_id = media_handle_upload( $field, $post_id );
		unset( $_FILES[$field] );
		if ( is_wp_error( $attachment_id ) ) { return new WP_Error( 'person_image_upload_failed', $attachment_id->get_error_message(), array( 'status' => 400 ) ); }
		if ( 'portrait' === $field ) { set_post_thumbnail( $post_id, $attachment_id ); }
		else { update_post_meta( $post_id, '_vcmmp_person_gravestone_id', (int) $attachment_id ); }
		$owned = get_post_meta( $post_id, '_vcmmp_person_owned_attachments', true );
		if ( ! is_array( $owned ) ) { $owned = array(); }
		$owned[] = (int) $attachment_id;
		update_post_meta( $post_id, '_vcmmp_person_owned_attachments', array_values( array_unique( array_map( 'absint', $owned ) ) ) );
		return (int) $attachment_id;
	}

	/** Create a pending notable-person suggestion using the same CPT, taxonomy and metadata as the website form. */
	public static function submit_person( WP_REST_Request $request ) {
		$authorization = (string) $request->get_header( 'authorization' );
		if ( preg_match( '/^Bearer\\s+([A-Za-z0-9._-]+)$/', $authorization, $matches ) ) {
			$token_user_id = self::validate_mobile_token( $matches[1] );
			if ( $token_user_id ) { wp_set_current_user( $token_user_id ); }
		}
		if ( ! post_type_exists( 'vcmmp_person' ) || ! taxonomy_exists( 'vcmmp_person_cat' ) ) {
			return new WP_Error( 'people_plugin_unavailable', 'افزونه معرفی چهره‌ها فعال نیست.', array( 'status' => 503 ) );
		}
		$name = sanitize_text_field( (string) $request->get_param( 'person_name' ) );
		$category_id = absint( $request->get_param( 'person_category' ) );
		$category = $category_id ? get_term( $category_id, 'vcmmp_person_cat' ) : null;
		$permission = rest_sanitize_boolean( $request->get_param( 'person_permission' ) );
		$honeypot = sanitize_text_field( (string) $request->get_param( 'website' ) );
		if ( '' !== $honeypot || ! $permission ) { return new WP_Error( 'invalid_person_submission', 'تأیید صحت اطلاعات الزامی است.', array( 'status' => 400 ) ); }
		if ( '' === $name || ! $category || is_wp_error( $category ) ) {
			return new WP_Error( 'person_fields_required', 'نام و دسته‌بندی چهره را انتخاب کنید.', array( 'status' => 400 ) );
		}
		$settings = get_option( 'vcmmp_settings', array() );
		$titles = (array) ( $settings['memorial_titles'] ?? array() );
		$prefix = sanitize_text_field( (string) $request->get_param( 'title_prefix' ) );
		if ( '' !== $prefix && ! in_array( $prefix, $titles, true ) ) { $prefix = ''; }
		$input = $request->get_param( 'custom_fields' );
		if ( is_string( $input ) ) { $decoded_input = json_decode( $input, true ); $input = is_array( $decoded_input ) ? $decoded_input : array(); }
		$input = is_array( $input ) ? $input : array();
		$values = array();
		foreach ( (array) ( $settings['fields'] ?? array() ) as $field ) {
			if ( ! is_array( $field ) ) { continue; }
			$key = sanitize_key( $field['key'] ?? '' );
			if ( '' === $key ) { continue; }
			$raw = (string) ( $input[$key] ?? '' );
			$type = $field['type'] ?? 'text';
			if ( 'number' === $type ) {
				$raw = strtr( $raw, array( '۰'=>'0','۱'=>'1','۲'=>'2','۳'=>'3','۴'=>'4','۵'=>'5','۶'=>'6','۷'=>'7','۸'=>'8','۹'=>'9','٠'=>'0','١'=>'1','٢'=>'2','٣'=>'3','٤'=>'4','٥'=>'5','٦'=>'6','٧'=>'7','٨'=>'8','٩'=>'9' ) );
				$value = is_numeric( $raw ) ? $raw : '';
			} else { $value = sanitize_textarea_field( $raw ); }
			if ( ! empty( $field['required'] ) && '' === trim( $value ) ) {
				return new WP_Error( 'person_field_required', 'تکمیل فیلد «' . sanitize_text_field( $field['label'] ?? $key ) . '» الزامی است.', array( 'status' => 400 ) );
			}
			$values[$key] = $value;
		}
		$submitter_name = is_user_logged_in() ? wp_get_current_user()->display_name : sanitize_text_field( (string) $request->get_param( 'submitter_name' ) );
		if ( '' === $submitter_name ) { return new WP_Error( 'submitter_required', 'نام معرفی‌کننده الزامی است.', array( 'status' => 400 ) ); }
		$ip = isset( $_SERVER['REMOTE_ADDR'] ) ? sanitize_text_field( wp_unslash( $_SERVER['REMOTE_ADDR'] ) ) : 'unknown';
		$rate_key = 'yhm_person_' . md5( $ip );
		$attempts = (int) get_transient( $rate_key );
		if ( $attempts >= 5 ) { return new WP_Error( 'person_rate_limited', 'تعداد معرفی‌ها زیاد است؛ بعداً دوباره تلاش کنید.', array( 'status' => 429 ) ); }
		set_transient( $rate_key, $attempts + 1, HOUR_IN_SECONDS );
		$bio = sanitize_textarea_field( (string) ( $values['bio'] ?? '' ) );
		$id = wp_insert_post( array(
			'post_type' => 'vcmmp_person',
			'post_status' => 'pending',
			'post_title' => $name,
			'post_content' => $bio,
			'post_author' => get_current_user_id(),
		), true );
		if ( is_wp_error( $id ) || ! $id ) { return new WP_Error( 'person_save_failed', 'ثبت معرفی انجام نشد. دوباره تلاش کنید.', array( 'status' => 500 ) ); }
		wp_set_object_terms( $id, array( $category_id ), 'vcmmp_person_cat', false );
		update_post_meta( $id, '_vcmmp_title_prefix', $prefix );
		foreach ( $values as $key => $value ) { update_post_meta( $id, '_vcmmp_custom_' . $key, $value ); }
		update_post_meta( $id, '_vcmmp_person_birth', sanitize_text_field( $values['birth'] ?? '' ) );
		update_post_meta( $id, '_vcmmp_person_death', sanitize_text_field( $values['death'] ?? '' ) );
		update_post_meta( $id, '_vcmmp_person_source', sanitize_text_field( (string) $request->get_param( 'person_source' ) ) );
		update_post_meta( $id, '_vcmmp_person_submitter_name', $submitter_name );
		update_post_meta( $id, '_vcmmp_person_submitter_contact', sanitize_text_field( (string) $request->get_param( 'submitter_contact' ) ) );
		$uploaded_images = array();
		foreach ( array( 'portrait', 'gravestone' ) as $image_field ) {
			$uploaded = self::upload_person_submission_image( $request, $image_field, $id );
			if ( is_wp_error( $uploaded ) ) {
				foreach ( $uploaded_images as $attachment_id ) { wp_delete_attachment( $attachment_id, true ); }
				wp_delete_post( $id, true );
				return $uploaded;
			}
			if ( $uploaded ) { $uploaded_images[] = $uploaded; }
		}
		return new WP_REST_Response( array( 'ok' => true, 'id' => (int) $id, 'status' => 'pending', 'message' => 'معرفی شما دریافت شد و پس از بررسی مدیریت نتیجه آن مشخص می‌شود.' ), 201 );
	}

	/** Paginated native archives for the homepage content sections. */
	public static function public_archive( WP_REST_Request $request ) {
		$section = sanitize_key( (string) $request->get_param( 'section' ) );
		$page = max( 1, absint( $request->get_param( 'page' ) ) );
		$per_page = max( 1, min( 50, absint( $request->get_param( 'per_page' ) ) ) );
		$args = array( 'post_status' => 'publish', 'posts_per_page' => $per_page, 'paged' => $page, 'orderby' => 'date', 'order' => 'DESC', 'ignore_sticky_posts' => true );
		switch ( $section ) {
			case 'memorials': $args['post_type'] = 'vcm_memorial'; break;
			case 'people': $args['post_type'] = 'vcmmp_person'; break;
			case 'announcements': $args['post_type'] = 'post'; $args['category_name'] = 'announcement'; break;
			case 'advertisements':
				$args['post_type'] = 'post';
				$ad_category = get_category_by_slug( 'advertisements' );
				if ( ! $ad_category ) { $ad_category = get_category_by_slug( 'tablighat' ); }
				if ( $ad_category ) { $args['cat'] = (int) $ad_category->term_id; } else { return rest_ensure_response( array( 'ok' => true, 'items' => array(), 'page' => $page, 'total_pages' => 0, 'total' => 0 ) ); }
				break;
			case 'articles':
				$args['post_type'] = 'post';
				$exclude = array();
				$announcement = get_category_by_slug( 'announcement' );
				$ad_category = get_category_by_slug( 'advertisements' );
				if ( ! $ad_category ) { $ad_category = get_category_by_slug( 'tablighat' ); }
				if ( $announcement ) { $exclude[] = (int) $announcement->term_id; }
				if ( $ad_category ) { $exclude[] = (int) $ad_category->term_id; }
				$args['category__not_in'] = $exclude;
				break;
			default: return new WP_Error( 'archive_section_invalid', 'بخش درخواستی معتبر نیست.', array( 'status' => 400 ) );
		}
		$query = new WP_Query( $args );
		$items = array();
		foreach ( $query->posts as $post ) { $items[] = self::serialize_post( $post ); }
		return rest_ensure_response( array( 'ok' => true, 'items' => $items, 'page' => $page, 'total_pages' => (int) $query->max_num_pages, 'total' => (int) $query->found_posts ) );
	}

	/** Return published posts and pages for native article, announcement and advertisement detail screens. */
	public static function content_detail( WP_REST_Request $request ) {
		$id = absint( $request['id'] );
		$post = get_post( $id );
		if ( ! $post || ! in_array( $post->post_type, array( 'post', 'page' ), true ) || 'publish' !== $post->post_status ) {
			return new WP_Error( 'content_not_found', 'مطلب موردنظر پیدا نشد.', array( 'status' => 404 ) );
		}
		$image = get_the_post_thumbnail_url( $post, 'large' );
		$categories = array();
		if ( 'post' === $post->post_type ) {
			$terms = get_the_category( $id );
			foreach ( (array) $terms as $term ) { $categories[] = sanitize_text_field( $term->name ); }
		}
		return rest_ensure_response( array(
			'ok' => true,
			'id' => $id,
			'title' => get_the_title( $post ),
			'content' => wp_strip_all_tags( strip_shortcodes( (string) $post->post_content ) ),
			'excerpt' => wp_trim_words( wp_strip_all_tags( get_the_excerpt( $post ) ), 50 ),
			'image' => $image ? $image : '',
			'date' => get_post_time( DATE_W3C, true, $post ),
			'categories' => $categories,
			'url' => get_permalink( $post ),
			'ceremony_label' => sanitize_text_field( (string) get_post_meta( $id, '_vcmca_ceremony_label', true ) ),
			'ceremony_date' => sanitize_text_field( (string) get_post_meta( $id, '_vcmca_ceremony_date', true ) ),
		) );
	}

	private static function request_user_owns_post( WP_REST_Request $request, $post_id ) {
		$authorization = (string) $request->get_header( 'authorization' );
		if ( ! preg_match( '/^Bearer\\s+([A-Za-z0-9._-]+)$/', $authorization, $matches ) ) { return false; }
		$user_id = self::validate_mobile_token( $matches[1] );
		return $user_id > 0 && (int) get_post_field( 'post_author', $post_id ) === (int) $user_id;
	}

	private static function request_user_can_collaborate( WP_REST_Request $request, $post_id ) {
		$authorization = (string) $request->get_header( 'authorization' );
		if ( ! preg_match( '/^Bearer\\s+([A-Za-z0-9._-]+)$/', $authorization, $matches ) ) { return false; }
		$user_id = self::validate_mobile_token( $matches[1] );
		$post = get_post( $post_id );
		return $user_id > 0 && $post && 'vcm_memorial' === $post->post_type && (int) $post->post_author !== (int) $user_id && ! self::member_can_manage_memorial( $post_id, $user_id );
	}

	/** Return only published memorial information for the native detail screen. */
	public static function memorial_detail( WP_REST_Request $request ) {
		$id = absint( $request->get_param( 'id' ) );
		$post = get_post( $id );
		if ( ! $post || ! in_array( $post->post_type, array( 'vcm_memorial', 'vcmmp_person' ), true ) || 'publish' !== $post->post_status ) {
			return new WP_Error( 'memorial_not_found', 'صفحه یادبود پیدا نشد.', array( 'status' => 404 ) );
		}
		$custom = array();
		$field_labels = array();
		$memorial_settings = get_option( 'vcmmp_settings', array() );
		if ( is_array( $memorial_settings['fields'] ?? null ) ) {
			foreach ( $memorial_settings['fields'] as $field ) {
				if ( is_array( $field ) && ! empty( $field['key'] ) && ! empty( $field['label'] ) ) {
					$field_labels[sanitize_key( $field['key'] )] = sanitize_text_field( $field['label'] );
				}
			}
		}
		$all_meta = get_post_meta( $id );
		foreach ( $all_meta as $key => $values ) {
			if ( 0 === strpos( $key, '_vcmmp_custom_' ) ) {
				$custom[substr( $key, strlen( '_vcmmp_custom_' ) )] = isset( $values[0] ) ? sanitize_text_field( maybe_unserialize( $values[0] ) ) : '';
			}
		}
		$portrait = get_the_post_thumbnail_url( $post, 'large' );
		if ( ! $portrait ) { $portrait = esc_url_raw( (string) ( $memorial_settings['default_portrait_image'] ?? $memorial_settings['default_memorial_image'] ?? '' ) ); }
		$stone_id = absint( get_post_meta( $id, '_vcmmp_gravestone_id', true ) );
		$stone = $stone_id ? wp_get_attachment_image_url( $stone_id, 'large' ) : '';
		if ( ! $stone ) { $stone = esc_url_raw( (string) ( $memorial_settings['default_gravestone_image'] ?? $memorial_settings['default_memorial_image'] ?? '' ) ); }
		$notes_query = new WP_Query( array(
			'post_type' => 'vcm_memorial_note', 'post_status' => 'publish',
			'posts_per_page' => 50, 'meta_key' => '_vcmmp_memorial_id',
			'meta_value' => $id, 'orderby' => 'date', 'order' => 'DESC',
		) );
		$notes = array();
		foreach ( $notes_query->posts as $note ) {
			$notes[] = array(
				'id' => (int) $note->ID,
				'name' => get_the_title( $note ),
				'body' => wp_strip_all_tags( $note->post_content ),
				'relation' => sanitize_text_field( (string) get_post_meta( $note->ID, '_vcmmp_relation', true ) ),
				'reply' => sanitize_textarea_field( (string) get_post_meta( $note->ID, '_vcmmp_owner_reply', true ) ),
			);
		}
		global $wpdb;
		$family_relations = array();
		$family_table = $wpdb->prefix . 'vcm_family_relations';
		$family_table_exists = $wpdb->get_var( $wpdb->prepare( 'SHOW TABLES LIKE %s', $wpdb->esc_like( $family_table ) ) );
		if ( $family_table_exists === $family_table ) {
			$family_rows = $wpdb->get_results( $wpdb->prepare(
				"SELECT r.related_memorial_id, r.relationship, r.is_auto, p.post_title FROM {$family_table} r INNER JOIN {$wpdb->posts} p ON p.ID = r.related_memorial_id WHERE r.memorial_id = %d AND p.post_type = 'vcm_memorial' AND p.post_status = 'publish' ORDER BY p.post_title ASC",
				$id
			) );
			foreach ( $family_rows as $family_row ) {
				$related_id = (int) $family_row->related_memorial_id;
				$family_relations[] = array(
					'id' => $related_id,
					'title' => sanitize_text_field( $family_row->post_title ),
					'relationship' => sanitize_text_field( $family_row->relationship ),
					'is_auto' => ! empty( $family_row->is_auto ),
					'image' => get_the_post_thumbnail_url( $related_id, 'thumbnail' ) ?: '',
				);
			}
		}
		return rest_ensure_response( array(
			'ok' => true, 'id' => $id, 'title' => get_the_title( $post ),
			'url' => get_permalink( $post ), 'portrait' => $portrait ? $portrait : '',
			'gravestone' => $stone ? $stone : '', 'fields' => $custom,
			'field_labels' => $field_labels,
			'bio' => sanitize_textarea_field( (string) get_post_meta( $id, '_vcmmp_bio', true ) ),
			'content' => wp_strip_all_tags( strip_shortcodes( (string) $post->post_content ) ),
			'post_type' => $post->post_type,
			'is_owner' => self::request_user_owns_post( $request, $post->ID ),
			'can_request_collaboration' => self::request_user_can_collaborate( $request, $post->ID ),
			'burial_lat' => (string) get_post_meta( $id, '_vcmmp_burial_lat', true ),
			'burial_lng' => (string) get_post_meta( $id, '_vcmmp_burial_lng', true ),
			'fatiha_count' => absint( get_post_meta( $id, '_vcmmp_fatiha_count', true ) ),
			'notes' => $notes,
			'family_relations' => $family_relations,
		) );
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
		if ( ! $image && in_array( $post->post_type, array( 'vcm_memorial', 'vcmmp_person' ), true ) ) {
			$memorial_settings = get_option( 'vcmmp_settings', array() );
			$image = esc_url_raw( (string) ( $memorial_settings['default_portrait_image'] ?? $memorial_settings['default_memorial_image'] ?? '' ) );
		}
		$ceremony_label = sanitize_text_field( (string) get_post_meta( $post->ID, '_vcmca_ceremony_label', true ) );
		if ( '' === $ceremony_label ) {
			$ceremony_type = (string) get_post_meta( $post->ID, '_vcmca_ceremony_type', true );
			$ceremony_labels = array( 'funeral' => 'تشییع و خاکسپاری', 'third' => 'مراسم سوم', 'seventh' => 'مراسم هفتم', 'fortieth' => 'مراسم چهلم', 'anniversary' => 'سالگرد', 'mourning' => 'مراسم ختم', 'other' => 'سایر مراسم' );
			$ceremony_label = $ceremony_labels[$ceremony_type] ?? '';
		}
		$ceremony_date = sanitize_text_field( (string) get_post_meta( $post->ID, '_vcmca_ceremony_date', true ) );
		$person_category = '';
		$person_badge_text = '';
		$person_badge_color = '';
		if ( 'vcmmp_person' === $post->post_type ) {
			$terms = get_the_terms( $post, 'vcmmp_person_cat' );
			if ( $terms && ! is_wp_error( $terms ) ) { $person_category = sanitize_text_field( $terms[0]->name ); }
			$person_settings = get_option( 'vcmmp_settings', array() );
			$person_badge_text = sanitize_text_field( $person_settings['person_badge_text'] ?? 'افراد مشهور' );
			$person_badge_color = sanitize_hex_color( $person_settings['person_badge_color'] ?? '#16a34a' ) ?: '#16a34a';
		}
		return array(
			'id' => (int) $post->ID,
			'title' => get_the_title( $post ),
			'url' => get_permalink( $post ),
			'excerpt' => wp_trim_words( wp_strip_all_tags( get_the_excerpt( $post ) ), 32 ),
			'image' => $image ? $image : '',
			'date' => get_post_time( DATE_W3C, true, $post ),
			'post_type' => $post->post_type,
			'ceremony_label' => $ceremony_label,
			'ceremony_date' => $ceremony_date,
			'person_category' => $person_category,
			'person_badge_text' => $person_badge_text,
			'person_badge_color' => $person_badge_color,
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
