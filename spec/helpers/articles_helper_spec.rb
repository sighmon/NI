require 'rails_helper'

describe ArticlesHelper, type: :helper do
  describe '#article_structured_data' do
    let(:issue) { FactoryBot.create(:issue, release: Time.zone.parse("2026-05-01 00:00:00")) }
    let(:article) do
      FactoryBot.create(
        :article,
        issue: issue,
        title: 'A "quoted" headline',
        teaser: '<p>Article "teaser" &amp; context</p>',
        author: "Jane O'Doe"
      )
    end

    it 'builds Article JSON-LD data' do
      data = helper.article_structured_data(article, issue)

      expect(data["@context"]).to eq("https://schema.org")
      expect(data["@type"]).to eq("Article")
      expect(data["headline"]).to eq('A "quoted" headline')
      expect(data["description"]).to eq('Article "teaser" & context')
      expect(data["datePublished"]).to match(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(Z|[+-]\d{2}:\d{2})\z/)
      expect(data["dateModified"]).to match(/\A\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(Z|[+-]\d{2}:\d{2})\z/)
      expect(data["author"]).to eq(
        "@type" => "Person",
        "name" => "Jane O'Doe"
      )
      expect(data["publisher"]["@type"]).to eq("Organization")
      expect(data["mainEntityOfPage"]["@id"]).to eq(issue_article_url(issue, article))
      expect(data["isAccessibleForFree"]).to eq(false)
      expect(data["hasPart"]).to eq(
        "@type" => "WebPageElement",
        "isAccessibleForFree" => false,
        "cssSelector" => ".paywall"
      )
    end

    it 'marks an inherently free article as freely accessible' do
      article.update!(trialarticle: true)

      data = helper.article_structured_data(article, issue)

      expect(data["isAccessibleForFree"]).to eq(true)
      expect(data).not_to have_key("hasPart")
    end
  end

  describe '#article_preview_html' do
    let(:article) do
      FactoryBot.create(
        :article,
        body: '<p>First paragraph</p><p>Second paragraph</p><p>Paid paragraph</p>'
      )
    end

    it 'returns the first two non-empty paragraphs from a stored body' do
      preview = helper.article_preview_html(article)

      expect(preview).to include('First paragraph', 'Second paragraph')
      expect(preview).not_to include('Paid paragraph')
      expect(Nokogiri::HTML.fragment(preview).css('p').length).to eq(2)
    end

    it 'derives a preview from the imported XML source when body is blank' do
      article.update!(
        body: nil,
        hide_author_name: true,
        source: <<~XML
          <story><elements><container order="1" element_type="html">
            <field type="paragraph">Source paragraph one</field>
            <field type="paragraph">Source paragraph two</field>
            <field type="paragraph">Source paragraph three</field>
          </container></elements></story>
        XML
      )

      preview = helper.article_preview_html(article)

      expect(preview).to include('Source paragraph one', 'Source paragraph two')
      expect(preview).not_to include('Source paragraph three')
    end
  end

  describe '#source_to_body' do
    let(:base_xml) do
      <<~XML
        <story>
          <elements>
            <container order="1" element_type="html">
              <field type="paragraph">First paragraph</field>
            </container>
          </elements>
        </story>
      XML
    end

    let(:article) do
      double(
        'Article',
        source: base_xml,
        author: 'Jane Doe',
        hide_author_name: hide_author_name
      )
    end

    context 'when author name is not hidden' do
      let(:hide_author_name) { false }

      it 'renders body HTML and appends an author note container' do
        html = helper.source_to_body(article)

        # paragraph from XML
        expect(html).to include('<p>First paragraph</p>')

        # auto-added author note
        expect(html).to include("<div class='author-note'>")
        expect(html).to include('<p>Jane Doe</p>')
      end
    end

    context 'when author name is hidden' do
      let(:hide_author_name) { true }

      it 'does not append an author note container' do
        html = helper.source_to_body(article)

        expect(html).to include('<p>First paragraph</p>')
        expect(html).not_to include("author-note")
        expect(html).not_to include('Jane Doe')
      end
    end

    context 'when article has no source' do
      let(:hide_author_name) { false }

      it 'returns an empty string' do
        article = double('Article', source: nil, author: 'Jane Doe', hide_author_name: false)
        expect(helper.source_to_body(article)).to eq("")
      end
    end
  end

  describe '#expand_image_tags' do
    let(:body) { 'Intro [File:1|cartoon|ns] Outro' }
    let(:image) do
      double(
        'Image',
        id: 1,
        credit: 'Photographer Name',
        caption: 'A caption',
        width: 600,
        height: 400
      )
    end

    before do
      # Image lookup
      allow(Image).to receive(:find).with('1').and_return(image)

      # data_url can be called with or without args
      allow(image).to receive(:data_url).and_return('http://example.com/image.jpg')

      # Tag helpers – we just need them to return something img-like
      allow(helper).to receive(:retina_image_tag)
        .and_return("<img src='http://example.com/image.jpg' />")
      allow(helper).to receive(:image_tag)
        .and_return("<img src='http://example.com/image.jpg' />")
    end

    it 'replaces [File:id|options] with an image div and meta tags' do
      # Pass a hash so debug[:debug] is safe
      html = helper.expand_image_tags(body, {})

      # basic structure, options "cartoon|ns" should give this class
      expect(html).to include("all-article-images article-image-cartoon no-shadow")

      # the img tag we stubbed
      expect(html).to include("<img src='http://example.com/image.jpg' />")

      # caption & credit divs
      expect(html).to include("<div class='new-image-credit'>Photographer Name</div>")
      expect(html).to include("<div class='new-image-caption'>A caption</div>")

      # schema.org meta tags
      expect(html).to include("itemprop='image'")
      expect(html).to include("itemprop='url'")
      expect(html).to include("itemprop='width'")
      expect(html).to include("itemprop='height'")
    end

    [[600, nil], [nil, 400], [0, 400], [600, 0]].each do |width, height|
      it "renders the image when its stored dimensions are #{[width, height].inspect}" do
        allow(image).to receive_messages(width: width, height: height)

        expect(helper.expand_image_tags(body, {})).to include('<img')
        expect(helper).to have_received(:retina_image_tag).with(
          'http://example.com/image.jpg', { alt: 'A caption', title: 'A caption', width: 600 }
        )
      end
    end

    it 'returns empty marker output when image is missing and debug is false' do
      allow(Image).to receive(:find).with('99')
        .and_raise(ActiveRecord::RecordNotFound)

      html = helper.expand_image_tags('X [File:99] Y')

      # the tag should disappear silently
      expect(html).to eq('X  Y')
      expect(html).not_to include('IMAGE 99 NOT FOUND')
    end

    it 'outputs a debug message when image is missing and debug is true' do
      allow(Image).to receive(:find).with('99')
        .and_raise(ActiveRecord::RecordNotFound)

      html = helper.expand_image_tags('X [File:99] Y', true)

      expect(html).to include('=== IMAGE 99 NOT FOUND! ===')
    end
  end
end
