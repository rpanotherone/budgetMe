import AsyncStorage from "@react-native-async-storage/async-storage";

const USER_KEY = "userDetails";

export type UserDetails = {
  name: string;
  email?: string;
};

export const saveUser = async (user: UserDetails) => {
  try {
    await AsyncStorage.setItem(USER_KEY, JSON.stringify(user));
  } catch (e) {
    console.error("Error saving user:", e);
  }
};

export const getUser = async (): Promise<UserDetails | null> => {
  try {
    const json = await AsyncStorage.getItem(USER_KEY);
    return json ? JSON.parse(json) : null;
  } catch (e) {
    console.error("Error loading user:", e);
    return null;
  }
};

export const clearUser = async () => {
  try {
    await AsyncStorage.removeItem(USER_KEY);
  } catch (e) {
    console.error("Error clearing user:", e);
  }
};
