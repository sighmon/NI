// This is a manifest file that'll be compiled into application.js, which will include all the files
// listed below.
//
// Any JavaScript/Coffee file within this directory, lib/assets/javascripts, vendor/assets/javascripts,
// or vendor/assets/javascripts of plugins, if any, can be referenced here using a relative path.
//
// It's not advisable to add code directly here, but if you do, it'll appear at the bottom of the
// the compiled file.
//
// WARNING: THE FIRST BLANK LINE MARKS THE END OF WHAT'S TO BE PROCESSED, ANY BLANK LINE SHOULD
// GO AFTER THE REQUIRES BELOW.
//
//= require jquery3
//= require jquery-ui
//= require rails-ujs
//= require jquery-fileupload/basic
//= require jquery-fileupload/vendor/tmpl

// Boostrap 4
// require jquery3  // to avoid errors
//= require popper
// require bootstrap // to avoid errors
//= require bootstrap-sprockets

//= require_tree .
//= require retina_image_tag
//= require highlighter/jQuery.highlighter
//= require URI
//= require country_state_select

var flip = 0;

jQuery(document).ready(function() {
	var flashNotifications = $("[data-flash-notifications]");

	if (flashNotifications.length) {
		var siteNotice = flashNotifications.find("[data-site-wide-notification]");
		var storageKey = "ni.dismissedSiteWideNotification";
		function restoreSiteNotice() {
			try {
				if (window.sessionStorage.getItem(storageKey) === siteNotice.attr("data-site-wide-notification")) {
					siteNotice.remove();
				}
			} catch (error) {
				// Storage may be unavailable in this browser.
			}
		}

		if (siteNotice.length) {
			restoreSiteNotice();
			$(window).on("pageshow", restoreSiteNotice);
		}

		var positionFlashNotifications = function() {
			var navbarHeight = $(".navbar.fixed-top").outerHeight();
			if (navbarHeight) {
				flashNotifications.css("top", navbarHeight);
			}
		};

		var dismissFlashNotification = function(notification) {
			notification.stop(true, true).slideUp(350, function() {
				notification.remove();
			});
		};

		positionFlashNotifications();
		$(window).on("resize", positionFlashNotifications);
		$("#navbarCollapse").on("shown.bs.collapse hidden.bs.collapse", positionFlashNotifications);

		flashNotifications.find(".alert").not("[data-site-wide-notification]").each(function(index) {
			var notification = $(this);
			window.setTimeout(function() {
				dismissFlashNotification(notification);
			}, 5000 + (index * 250));
		});

		flashNotifications.on("click", "[data-dismiss='alert']", function(event) {
			event.preventDefault();
			event.stopPropagation();
			var notification = $(this).closest(".alert");
			if (notification.is(siteNotice)) {
				try {
					window.sessionStorage.setItem(storageKey, siteNotice.attr("data-site-wide-notification"));
				} catch (error) {
					// The close button still dismisses the notice on this page.
				}
			}
			dismissFlashNotification(notification);
		});
		flashNotifications.addClass("flash-notifications");
		flashNotifications.find("[data-dismiss='alert']").prop("hidden", false);
	}

	// Tooltips for Magazine list page
    // $(".issue-cover-list img").tooltip();

    // Toggle to show/hide divs .div-to-flip using .flip-button
    $(".flip-button").click(function() {
		$(".div-to-flip").fadeToggle( flip++ % 2 == 0 );
	});
	
	// Article's top image height = 1/3 of its width
	$(window).ready(updateHeight);
	$(window).resize(updateHeight);

	function updateHeight()
	{
		var articleImageDiv = $('.article-image-top');
		var articleImageWidth = articleImageDiv.width() / 2;
	
		articleImageDiv.css('height', articleImageWidth);
	}
	
	// To fix touch dropdown menu issues
	/* https://github.com/twitter/bootstrap/issues/2975#issuecomment-6659992 */
	$('body').on('touchstart.dropdown', '.dropdown-menu', function (e) { e.stopPropagation(); });

});

