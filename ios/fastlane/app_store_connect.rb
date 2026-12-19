# frozen_string_literal: true

# A minimal App Store Connect API client for what spaceship has no models for (in-app purchases) and for
# reading the listing back. The token is anything that responds to `text` (Spaceship::ConnectAPI::Token).

require "json"
require "net/http"
require "uri"

class AppStoreConnect
  HOST = "https://api.appstoreconnect.apple.com"

  class Error < StandardError; end

  def initialize(token)
    @token = token
  end

  # The response body, or nil when there is no such resource.
  def get(path)
    perform(Net::HTTP::Get, path, nil, missing_is_nil: true)
  end

  # Every item of a collection, following its pages.
  def list(path)
    items = []
    while path
      page = perform(Net::HTTP::Get, path, nil)
      items.concat(page.fetch("data"))
      path = page.dig("links", "next")
    end
    items
  end

  def post(path, body)
    perform(Net::HTTP::Post, path, body)
  end

  def patch(path, body)
    perform(Net::HTTP::Patch, path, body)
  end

  def delete(path)
    perform(Net::HTTP::Delete, path, nil)
  end

  # Sends one part of an asset to the URL App Store Connect reserved for it (no API token there).
  def upload(operation, bytes)
    uri = URI(operation.fetch("url"))
    request = Net::HTTPGenericRequest.new(operation.fetch("method"), true, true, uri)
    operation.fetch("requestHeaders").each { |header| request[header["name"]] = header["value"] }
    request.body = bytes.byteslice(operation.fetch("offset"), operation.fetch("length"))
    response = start(uri) { |http| http.request(request) }
    raise Error, "Uploading the file failed with HTTP #{response.code}" unless response.is_a?(Net::HTTPSuccess)
  end

  private

  def perform(type, path, body, missing_is_nil: false)
    uri = URI(path.start_with?("http") ? path : "#{HOST}#{path}")
    request = type.new(uri)
    request["Authorization"] = "Bearer #{@token.text}"
    if body
      request["Content-Type"] = "application/json"
      request.body = JSON.generate(body)
    end
    response = start(uri) { |http| http.request(request) }
    return nil if missing_is_nil && response.code == "404"
    raise Error, "#{request.method} #{uri.path}: #{failure(response)}" unless response.is_a?(Net::HTTPSuccess)

    response.body.to_s.empty? ? {} : JSON.parse(response.body)
  end

  def start(uri, &block)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 30, read_timeout: 120, &block)
  end

  # Apple's explanation of a failed request, or the status when the body isn't Apple's error format.
  def failure(response)
    details = JSON.parse(response.body.to_s).fetch("errors").map { |error| error["detail"] || error["title"] }
    "HTTP #{response.code}: #{details.join('; ')}"
  rescue JSON::ParserError, KeyError
    "HTTP #{response.code}"
  end
end
