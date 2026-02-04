const functions = require('firebase-functions');
const axios = require('axios');
const cors = require('cors')({ origin: true });

// JioSaavn API Base URL
const SAAVN_API_URL = 'https://www.jiosaavn.com/api.php';

exports.saavn = functions.region('asia-southeast1').https.onRequest((req, res) => {
    return cors(req, res, async () => {
        try {
            // Forward exactly what the client sends
            const params = req.query;

            const response = await axios.get(SAAVN_API_URL, {
                params,
                headers: {
                    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.124 Safari/537.36',
                    'Accept': 'application/json',
                    'Accept-Language': 'en-US,en;q=0.9',
                },
                timeout: 10000 // 10s timeout
            });

            // Cache the response for 1 hour (3600 seconds) in CDN
            res.set('Cache-Control', 'public, max-age=3600, s-maxage=3600');

            // Send the data back to the client
            return res.status(200).json(response.data);
        } catch (error) {
            console.error('Saavn Proxy Error:', error.message);

            if (error.response) {
                // The request was made and the server responded with a status code
                return res.status(error.response.status).json({
                    error: 'External API Error',
                    message: error.message
                });
            } else if (error.request) {
                // The request was made but no response was received
                return res.status(504).json({
                    error: 'Gateway Timeout',
                    message: 'No response from Saavn API'
                });
            } else {
                // Something happened in setting up the request that triggered an Error
                return res.status(500).json({
                    error: 'Internal Server Error',
                    message: error.message
                });
            }
        }
    });
});
