package main

import (
	"context"
	"fmt"
	pb "github.com/GoogleCloudPlatform/microservices-demo/src/frontend/genproto"
)

// Constants from original main.go that are referenced in handlers
const (
	defaultCurrency = "USD"
	cookieMaxAge    = 60 * 60 * 48
	cookiePrefix    = "shop_"
	cookieCurrency  = cookiePrefix + "currency"
)

var (
	baseUrl             = ""
	deploymentDetailsMap = map[string]string{} // Add this to prevent template errors
)

// Static currency data - eliminates all currency service calls
var staticCurrencyRates = map[string]float64{
	"EUR": 1.0,
	"USD": 1.1305,
	"JPY": 126.40,
	"BGN": 1.9558,
	"CZK": 25.592,
	"DKK": 7.4609,
	"GBP": 0.85970,
	"HUF": 315.51,
	"PLN": 4.2996,
	"RON": 4.7463,
	"SEK": 10.5375,
	"CHF": 1.1360,
	"ISK": 136.80,
	"NOK": 9.8040,
	"HRK": 7.4210,
	"RUB": 74.4208,
	"TRY": 6.1247,
	"AUD": 1.6072,
	"BRL": 4.2682,
	"CAD": 1.5128,
	"CNY": 7.5857,
	"HKD": 8.8743,
	"IDR": 15999.40,
	"ILS": 4.0875,
	"INR": 79.4320,
	"KRW": 1275.05,
	"MXN": 21.7999,
	"MYR": 4.6289,
	"NZD": 1.6679,
	"PHP": 59.083,
	"SGD": 1.5349,
	"THB": 36.012,
	"ZAR": 16.0583,
}

var staticSupportedCurrencies = []string{
	"EUR", "USD", "JPY", "BGN", "CZK", "DKK", "GBP", "HUF",
	"PLN", "RON", "SEK", "CHF", "ISK", "NOK", "HRK", "RUB",
	"TRY", "AUD", "BRL", "CAD", "CNY", "HKD", "IDR", "ILS",
	"INR", "KRW", "MXN", "MYR", "NZD", "PHP", "SGD", "THB", "ZAR",
}

// Whitelisted currencies that are supported in the frontend UI
var whitelistedCurrencies = map[string]bool{
	"USD": true,
	"EUR": true,
	"CAD": true,
	"JPY": true,
	"GBP": true,
	"TRY": true,
}

// Static currency conversion - NO external service calls
func (fe *frontendServer) convertCurrencyStatic(ctx context.Context, money *pb.Money, targetCurrency string) (*pb.Money, error) {
	fromCurrency := money.GetCurrencyCode()
	
	// Same currency - instant return (most common case)
	if fromCurrency == targetCurrency {
		return money, nil
	}
	
	// Get static exchange rates
	fromRate, fromExists := staticCurrencyRates[fromCurrency]
	toRate, toExists := staticCurrencyRates[targetCurrency]
	
	if !fromExists || !toExists {
		return nil, fmt.Errorf("unsupported currency conversion: %s -> %s", fromCurrency, targetCurrency)
	}
	
	// Static conversion calculation
	euros := float64(money.GetUnits()) / fromRate
	targetAmount := euros * toRate
	
	// Handle nanos conversion
	eurosNanos := float64(money.GetNanos()) / fromRate
	targetNanos := eurosNanos * toRate
	
	return &pb.Money{
		CurrencyCode: targetCurrency,
		Units:        int64(targetAmount),
		Nanos:        int32(targetNanos),
	}, nil
}

// Static supported currencies - NO external service calls
func (fe *frontendServer) getCurrenciesStatic(ctx context.Context) ([]string, error) {
	var out []string
	for _, c := range staticSupportedCurrencies {
		if _, ok := whitelistedCurrencies[c]; ok {
			out = append(out, c)
		}
	}
	return out, nil
}