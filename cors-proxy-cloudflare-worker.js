// CORS Proxy for Cloudflare Workers
// Handles JioSaavn API and other external resources

addEventListener('fetch', event => {
    event.respondWith(handleRequest(event.request))
})

async function handleRequest(request) {
    const url = new URL(request.url)

    // Extract target URL from query parameter or path
    // Format: https://worker.workers.dev/?https://target-url.com
    let targetUrl = ''

    const urlString = request.url
    if (urlString.includes('/?')) {
        targetUrl = urlString.substring(urlString.indexOf('/?') + 2)
    } else if (url.search && url.search.length > 1) {
        targetUrl = url.search.substring(1)
    } else {
        const path = url.pathname.substring(1)
        if (path.startsWith('http')) {
            targetUrl = path + url.search
        }
    }

    // Decode if URL-encoded
    if (targetUrl) {
        try {
            // Only decode if it looks encoded (contains % or doesn't start with http)
            if (targetUrl.includes('%') || !targetUrl.startsWith('http')) {
                targetUrl = decodeURIComponent(targetUrl)
            }
        } catch (e) {
            // Use original if decode fails
        }
    }

    // Validate target URL
    if (!targetUrl || !targetUrl.startsWith('http')) {
        return new Response('Invalid URL. Usage: https://worker.workers.dev/?https://target-url.com', {
            status: 400,
            headers: {
                'Content-Type': 'text/plain',
                'Access-Control-Allow-Origin': '*'
            }
        })
    }

    // Handle preflight OPTIONS requests
    if (request.method === 'OPTIONS') {
        return new Response(null, {
            status: 204,
            headers: {
                'Access-Control-Allow-Origin': '*',
                'Access-Control-Allow-Methods': 'GET, POST, PUT, DELETE, OPTIONS',
                'Access-Control-Allow-Headers': '*',
                'Access-Control-Max-Age': '86400',
            }
        })
    }

    try {
        // Create clean headers for target request
        // DO NOT forward Host, Origin, Referer headers as they break API calls
        const targetHeaders = new Headers()

        // Only copy safe headers
        const safeHeaders = [
            'accept',
            'accept-language',
            'content-type',
            'user-agent'
        ]

        for (const [key, value] of request.headers.entries()) {
            const lowerKey = key.toLowerCase()
            if (safeHeaders.includes(lowerKey)) {
                targetHeaders.set(key, value)
            }
        }

        // Make request to target URL with clean headers
        const targetRequest = new Request(targetUrl, {
            method: request.method,
            headers: targetHeaders,
            body: request.method !== 'GET' && request.method !== 'HEAD' ? request.body : undefined,
        })

        // Fetch from target
        const response = await fetch(targetRequest)

        // Clone response and add CORS headers
        const responseHeaders = new Headers(response.headers)
        responseHeaders.set('Access-Control-Allow-Origin', '*')
        responseHeaders.set('Access-Control-Allow-Methods', 'GET, POST, PUT, DELETE, OPTIONS')
        responseHeaders.set('Access-Control-Allow-Headers', '*')
        responseHeaders.set('Access-Control-Expose-Headers', '*')

        return new Response(response.body, {
            status: response.status,
            statusText: response.statusText,
            headers: responseHeaders
        })

    } catch (error) {
        return new Response(JSON.stringify({
            error: error.message,
            targetUrl: targetUrl
        }), {
            status: 500,
            headers: {
                'Content-Type': 'application/json',
                'Access-Control-Allow-Origin': '*',
            }
        })
    }
}
