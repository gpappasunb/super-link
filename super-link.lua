--[[
--- Pandoc filter that interprets special spans or citations and transforms them into links. 

# super-link Pandoc Filter Documentation

A Lua filter that transforms specially formatted Span elements and Cite citations into hyperlinks using predefined configurations.

## Installation

1. Save `super-link.lua` in your project
2. Add to Pandoc command: `--lua-filter=super-link.lua`

## Execution 

Run Pandoc with the Lua filter:

  pandoc -s input.md -t html --lua-filter=super-link.lua -o output.html


## Configuration

Predefined link types in `LINKS` table:
```lua
LINKS = {
  wiki = { url = "https://en.wikipedia.org/wiki", encode = true },
  pubmed = { url = "https://pubmed.ncbi.nlm.nih.gov/", before = "pubmed:" },
  doi = { url = "https://doi.org/" },
  google = { url = "https://www.google.com/search?q=", encode = true }
  -- ... etc
}

## Formatting spans 

Spans in markdown are inline elements specified as:

  [text]{#id .class option1=true}

1. The rendered text inside square brackets
#. id - with the prefix `#` 
#. class -  with the prefix `.` 
#. options - as key=value pairs separated by spaces 


This filter recognizes specially formatted spans that contain the **mandatory** id -> `#l`. This can be changed in the source code (variable `IDNAME`). The text in the span is used as a _query_ string that will be added to the link's URL (see below).

The other required piece is the link type. It is the key of a table (variable `LINKS`) that contains several configurations for the link. The user can dynamically extend/modify the configurations in the document metadata section (see below). The configuration contain the following fields:

- url (mandatory) - full url 
- before - Prefix to the link text
- after - Suffix to the link text
- encode 

### Hard coded links 

Here is the list of predefined link types, accessible by the name (single word) provided (capitalization is important!):

wiki 
:  Wikipedia article  
pubmed
:  Pubmed article  
doi
:  DOI article
github
:  Github project 
youtube
:  Youtube video 
google 
:  Google search term
duck 
:  Duckduckgo search term


### Creating the super link

Using one of the pre-configured keys above, there are two ways to access to associate the special span with an URL:

1. Class name 

    [Albert_Einstein]{#l .wiki}

2. Attribute named type

    [Albert_Einstein]{#l type=wiki}

First, remember that the span id should be `#l`. Then the particular link is associated given the class (`.wiki`, the dot is important) or by the option `type` (no spaces after =wiki).

Other examples: 

| Markup | Rendering |
|--------|-----------|
| `[11111111]{#l .pubmed}` | [11111111]{#l .pubmed}|
| `[10.1155/2000/562159]{#l .doi}` | [10.1155/2000/562159]{#l .doi}|

### Resulting URL 

The text in square brackets is used to compose the final URL. This value is appended to the URL provided in the configurations. So the span `[11111111]{#l .pubmed}` triggers the composition of the final URL: `https://pubmed.ncbi.nlm.nih.gov/11111111`. By default the link text is equal to the provided text, that we call _query_. 

### Span options 

It is possible to customize the text appearance by providing some options to the span.

#### Option title: modifying the link text 

The markup 
`[11111111]{#l .pubmed title="Article to read"}`
is rendered to: 
[11111111]{#l .pubmed title="Article to read"}

#### Other options

The are two other options `before` and `after` that are added to the link text. In the example below, the before text can be an icon (unicode or emoji):

`[Pandoc]{#l type=google before="🔍" after=" (search in Google)"}` 

is rendered to: 
[Pandoc]{#l type=google before="🔍" after=" (search in Google)"}

For some of the links, the configurations are predefined. In the case of Duckduckgo link (`duck`) the config already contains the `before` option, that can be explicitly overridden by the user: 

* `[Pandoc]{#l .duck}` is rendered to: [Pandoc]{#l .duck}
* `[Pandoc]{#l .duck before="Search" after=" (Duckduckgo)"}` is rendered to: [Pandoc]{#l .duck before="Search" after=" (Duckduckgo)"}


## Formatting citations 

In Pandoc's markdown, the (citation syntax)[https://pandoc.org/MANUAL.html#citation-syntax] is: 

    [prefix @key suffix]

where the mandatory item is `@key` and the prefix and suffix are optional. 

In this filter these items have a fixed meaning: 

1. prefix is the _query_ (mandatory)
2. @key is the link class name, defined as the keys of the LINKS table (mandatory)
3. suffix is the link title (optional)

The format to trigger the link creation using a citation element is: 

`[11111111 @pubmed]` ⇒ [11111111 @pubmed]

The markup above is exactly the same as the span above: 

* `[11111111 @pubmed]`
* `[11111111]{#l .pubmed}`  
* `[11111111]{#l type=pubmed}`  

### Adding a title to the citation

The rendered link text is specified as the suffix of the citation: 

`[11111111 @pubmed Article to read]` ⇒ [11111111 @pubmed Article to read]

NOTE 
:  In the case of citations it is not possible to use options (title, before and after)

## Document metadata

The user can add new links by including a special configuration in the document metadata section. The metadata key should be the same as specified in the variable `FILTERNAME`, which is by default: `super-link`.

  ---
  author: Georgios Pappas Jr
  super-link:
    githubsearch:
      url: http://gitbug.com/
      before: "Search GitHub: "
    dockerhub: "https://hub.docker.com/search?q="
  ---

  `[pandoc]{#l .githubsearch}` ⇒ [pandoc]{#l .githubsearch} 

  `[ubuntu @dockerhub Ubuntu Docker images]` ⇒ [ubuntu @dockerhub Ubuntu Docker images]

Notice that the structure of the metadata should be given exactly as above (with the proper indentation). The elements inside the super-link entry should be the name of the new link config, followed by a simple string (the url) or an object containing the same keys as in the LINKS table. 

-- @author Georgios Pappas Jr 
-- 
 super-links.lua
--]]

-- require("mobdebug").start()

--- Percent-encodes text for use in a URL. Slashes are kept, as in DOIs.
local function url_escape(s)
  return (s:gsub("[^%w%-%._~/]", function(c) return string.format("%%%02X", c:byte()) end))
end

------------------------ General configuration ------------------------

-- The id of the span that triggers transformation to link
local IDNAME = "l"
local FILTERNAME = "super-link"
-- Link configurations
local LINKS = {
  wiki = {
    url = "https://en.wikipedia.org/wiki",
    encode = true,
    before = "",
    after = ""
  },
  pubmed = {
    url = "https://pubmed.ncbi.nlm.nih.gov/",
    before = "pubmed:"
  },
  doi = {
    url = "https://doi.org/",
    before = "DOI:"
  },
  -- A plain string is interpreted as the URL (transformed to a table with url key)
  github = "https://github.com/",
  githubsearch = {
    url =  "https://github.com/search?q=",
    encode = true,
  },
  google = {
    url = "https://www.google.com/search?q=",
    encode = true,
    before = "🔎:",
    after = ""
  },
  duck = {
    url = "https://duckduckgo.com/?q=",
    encode = true,
    before = "🦆:"
  },
  youtube = {
    url =  "https://www.youtube.com/",
    before = "🎥:"
  },
  YOUTUBE = {
    url =  "https://www.youtube.com/",
    template = "%url%results?search_query=%query%",
    before = "Search Youtube:"
  },
}


--- Merges two tables, with the second table taking precedence over the first if keys are shared.
-- @param table First table
-- @param table Second table
-- An entry of the second table is a URL or a table of settings (url, before...)
-- @return Merged table
local function merge_tables(t1, t2)
  local res = {}
  
  for k,v in pairs(t1) do res[k] = v end
  for k,v in pairs(t2) do
    if pandoc.utils.type(v) == "table" then
      res[k] = {}
      for name, value in pairs(v) do res[k][name] = pandoc.utils.stringify(value) end
    else
      res[k] = pandoc.utils.stringify(v)
    end
  end
  return res
end

--- Concatenates the contents of a pandoc.List to a string.
-- @param pandoc.List to be merged 
-- @param separator a string to separate the elements. Default is a space 
-- @return Joined string
function join_pandoc_list(pandocList,separator)
  local result = {}
  separator = separator or " "

  for _, item in ipairs(pandocList) do
    table.insert(result, pandoc.utils.stringify(item))
  end

  return table.concat(result, separator)
end

--- Checks if the last character of a string is letter 
function last_char_is_letter(str)
  -- Check if string is empty
  if #str == 0 then
      return false
  end
  
  -- Get last character
  local last_char = string.sub(str, -1)
  
  -- Check if it's a letter using pattern matching
  return string.match(last_char, "%a") ~= nil
end

--- Gets the link config from LINKS table.
-- @param link_type string The key in LINKS table containing the link config
-- @return table with link config. One mandatory key is url
local function get_link_config(link_type)
  local config = LINKS[link_type] or {}

  if type(config) == "string" then
    return {url = config}
  end
  return config
end

--- Renders a link.
-- @param link_config table with link description taken from LINKS 
-- @param query string containing the query to be appended to URL 
-- @param span pandoc.Span or string containing the title to be rendered 
-- @param class string or pandoc.List containing the classes to associate with the link 
-- @return a Pandoc.Link object
local function render_link(link_config, query, span, class)
  if not link_config then return nil end

  query = pandoc.utils.stringify(query)
  -- Getting the URL
  local url = link_config.url
  if url then url = pandoc.utils.stringify(url) else return nil end

  -- Check if the URL ends with a '/'
  if last_char_is_letter(url) then 
    -- Add a '/' at the end
    url = url .. '/'
  end

  local title = query
  local before = link_config.before or ""
  local after = link_config.after or ""
  local classes = ""
  if span.t == "Span" then
    title = span.attributes.title or query
    before = span.attributes.before or before
    after = span.attributes.after or after
    classes = span.attributes.type or join_pandoc_list(span.classes)
    -- classes = {class = span.attributes.type or join_pandoc_list(span.classes)}
  elseif type(span) == "string" or pandoc.utils.stringify(span) == "Inline" then
    title = pandoc.utils.stringify(span)
    -- classes = {class = class or ""}
    classes =  class or ""
    -- classes = {class = join_pandoc_list({class, FILTERNAME}) or ""}
  end
  -- class attributes. The provided classes plus the FILTERNAME
  classes = {class = join_pandoc_list({classes, FILTERNAME}), target="_blank"}
  -- encode query if necessary 
  -- TODO: encode if text contains special characters or spaces
  query = url_escape(query)
  -- Process before/after to create the display text
  local display_text = before .. title .. after

  -- Compose the final URL by appending the query string to the URL
  local final_url = url .. query

  --- If a template exists for the config then substitute
  --- the url and query hard-coded in it
  local template = span.attributes and span.attributes.template or link_config.template
  if template then 
    -- Functions as replacements, because "%" is special in a replacement string
    final_url = template:gsub("%%url%%", function() return url end)
    final_url = final_url:gsub("%%query%%", function() return query end)
  end
  -- TODO: Create a template to render the URL 
  local link = pandoc.Link(
  -- pandoc.Str(display_text),
    display_text,
    final_url,
    query,
    classes
  )

  return link
end


--- Processes the span that will be transformed to a link.
--- The important feature of the Span is that its #id is IDNAME
-- @return pandoc.Link if the span has the proper id
local function process_span_link(span)
  -- Checking if the span has the proper id
  if span.identifier ~= IDNAME then return nil end
  -- The link type is a key in LINKS table. 
  -- In the span it can be defined either by:
  --  * class name specified in the span ([]{#l .theclass} -> theclass) 
  --  * the value in `type` argument ([]{#l type=theclass} -> theclass) 
  local link_type = span.attributes["type"] or
                    (span.classes[1] and span.classes[1]:gsub("^%.", ""))
  
  -- Return if not in LINKS table
  if not link_type or not LINKS[link_type] then return nil end
  
  -- Get the link configuration from LINKS
  local link_config = get_link_config(link_type)
  -- The query is the span content (inside square brackets)
  -- [query]{#l .wiki} -> query
  local query = pandoc.utils.stringify(span)

  -- if not query or query == "" then return nil end
  
  -- Render link
  local result = render_link(link_config, query, span)

  return result
  
end

--- Merges document metadata to LINKS variable.
--- This variable contains a table with link details, such as
--- URL, text before and after and necessity of encoding
local function get_metadata(meta)
  if meta[FILTERNAME] then
    LINKS = merge_tables(LINKS, meta[FILTERNAME])
  end
  return meta
end


--[[
================= Citation =====================
--]]

--- Changes a pandoc Cite to a link.
--- Gets the citation id (@wiki) checks if it is included in the LINKS table 
--- then takes the prefix as the query and the suffix as the title 
-- @return pandoc.Link
function process_cite(cite)
  local citation = cite.citations[1]
  if citation and citation.id then
    local class = citation.id
    local link_config = LINKS[class]
    local query = citation.prefix or ""
    local title = pandoc.utils.stringify(citation.suffix)
    -- Without a title, show the query
    if title == "" then title = pandoc.utils.stringify(query) end
    -- Render link
    local result = render_link(link_config, query, title, class)

    return result
  end
  return cite
end


----------------------- Processing ------------------------------

return {
  {Meta = get_metadata},
  { 
    Span = process_span_link,
    Cite = process_cite
  }
}