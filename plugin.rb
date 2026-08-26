# name: gipso-event-participation
# about: Show event participation messages below event details
# version: 0.10
# authors: Ludo Vangilbergen

register_asset "stylesheets/common/event_participation_message.scss"


after_initialize do
  module ::GipsoEventParticipation
    class Engine < ::Rails::Engine
      engine_name "gipso_event_participation"
      isolate_namespace GipsoEventParticipation
    end
  end

  # require_dependency "discourse_post_event/invitee"

  # Extra veld aan PostSerializer

add_to_serializer(:post, :event_participation_message,
  include_condition: -> { 
	object.event.present? &&
	object.event.custom_fields["participants_group_name"].present?
  }
) do
  event = object.event
  user  = scope.user
  type  = "info"          # default

  msg =
    if user.nil?
      type = "warning"
      I18n.t("js.gipso_event.message.login_required")
    else
      invitee = event.invitees.find_by(user_id: user.id)
      case invitee&.status
      when nil
        type = "info"
        I18n.t("js.gipso_event.message.not_registered")
      when DiscourseEvents::Events::Invitee.statuses[:going]
      	type = "success"
      	# ✅ juiste URL naar eerste topic in de categorie
      	group_name = event.custom_fields["participants_group_name"]
      	url = "#"
      	if group_name.present?
        	category = Category.find_by(name: group_name)
        	first_topic = category&.topics&.order(:id)&.first
        	url = "/t/#{first_topic.slug}/#{first_topic.id}" if first_topic
      	end
      	msg = I18n.t("js.gipso_event.message.going", url: url)
      when DiscourseEvents::Events::Invitee.statuses[:not_going]
        type = "warning"
        I18n.t("js.gipso_event.message.not_going")
      else
        type = "info"
        "Onbekende status"
      end
    end

  { message: msg, type: type }   # ← geef een hash terug
end


  #
  # Hooks op RSVP events
  #
  DiscourseEvents::Events::Invitee.class_eval do
    after_create_commit do
      handle_group_membership
      publish_message
    end

    after_update_commit do
      handle_group_membership
      publish_message
    end

    after_destroy_commit do
      remove_from_group
      publish_message(true)
    end

    private

def handle_group_membership
  group_name = event.custom_fields["participants_group_name"]
  return if group_name.blank?

  group = Group.find_by(name: group_name)
  return unless group

  if status == DiscourseEvents::Events::Invitee.statuses[:going]
    # Voeg gebruiker toe aan de groep
    group.add(user) unless group.users.include?(user)

    # 👀 Laat gebruiker de categorie observeren
    category = Category.find_by(name: group_name)
    if category
      CategoryUser.find_or_create_by(user: user, category: category) do |cu|
        cu.notification_level = CategoryUser.notification_levels[:watching]
      end
    end
  else
    # Verwijder gebruiker uit groep
    group.remove(user) if group.users.include?(user)

    # Eventueel: stop observeren van categorie
    category = Category.find_by(name: group_name)
    if category
      CategoryUser.where(user: user, category: category).destroy_all
    end
  end
end


def remove_from_group
  group_name = event.custom_fields["participants_group_name"]
  return if group_name.blank?

  group = Group.find_by(name: group_name)
  return unless group

  # Verwijder uit de groep
  group.remove(user) if group.users.include?(user)

  # ❗️Nieuw: stop met volgen/observeren van de categorie
  if (category = Category.find_by(name: group_name))
    CategoryUser.where(user: user, category: category).destroy_all
  end
end


    def publish_message(force_not_registered = false)
      return if event.custom_fields["participants_group_name"].blank?
      msg =
        if force_not_registered
          I18n.t("js.gipso_event.message.not_registered")
        else
          case status
          when DiscourseEvents::Events::Invitee.statuses[:going]
            group_name = event.custom_fields["participants_group_name"]
            if group_name.present?
              category = Category.find_by(name: group_name)
              first_topic = category&.topics&.order(:id)&.first
              if first_topic
                I18n.t(
                  "js.gipso_event.message.going",
                  url: "/t/#{first_topic.slug}/#{first_topic.id}"
                )
              else
                I18n.t("js.gipso_event.message.going", url: "#")
              end
            else
              I18n.t("js.gipso_event.message.going", url: "#")
            end
          when DiscourseEvents::Events::Invitee.statuses[:not_going]
            I18n.t("js.gipso_event.message.not_going")
          else
            I18n.t("js.gipso_event.message.not_registered")
          end
        end

type =
  if force_not_registered
    "info"
  else
    case status
    when DiscourseEvents::Events::Invitee.statuses[:going]
      "success"
    when DiscourseEvents::Events::Invitee.statuses[:not_going]
      "dank"      # of "info", afhankelijk van je ontwerp
    else
      "warning"
    end
  end


      MessageBus.publish(
        "/discourse-event-updates",
        { 
	   post_id: post_id,
 	   event_participation_message: {
		message: msg,
		type: type
	   }
	}
      )
    end
  end
end
